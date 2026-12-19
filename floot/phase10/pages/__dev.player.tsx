import { useEffect, useRef, useState } from "react";
import {
  ArrowDown,
  ArrowUp,
  ArrowUpRight,
  AudioLines,
  CheckCircle2,
  ChevronDown,
  CirclePlus,
  ListMusic,
  ListPlus,
  ListStart,
  MoreHorizontal,
  Pause,
  Play,
  Repeat,
  Repeat1,
  Shuffle,
  SkipBack,
  SkipForward,
  Trash2,
  X,
} from "lucide-react";
import { getMedia, samples } from "../endpoints/__dev/player_GET.schema";
import styles from "./__dev.player.module.css";

const collections = [
  { name: "Night drive", ids: [0, 2, 4, 7] },
  { name: "Slow mornings", ids: [1, 3, 5, 6] },
  { name: "All samples", ids: samples.map((_, i) => i) },
];
type Session = {
  name: string;
  list: number[];
  normal: number[] | null;
  current: number;
  repeat: number;
  saved: number[];
};
const key = "sidewave.p10.preview";
const fresh: Session = {
  name: collections[0].name,
  list: collections[0].ids,
  normal: null,
  current: 0,
  repeat: 0,
  saved: [],
};
function initial(): Session {
  try {
    const v: Session = JSON.parse(localStorage.getItem(key) || "null");
    const ids = (a: number[]) =>
      Array.isArray(a) &&
      a.every((i) => Number.isInteger(i) && samples[i]) &&
      new Set(a).size === a.length;
    if (
      v &&
      typeof v.name === "string" &&
      ids(v.list) &&
      ids(v.saved) &&
      v.list.includes(v.current) &&
      [0, 1, 2].includes(v.repeat) &&
      (v.normal === null ||
        (ids(v.normal) &&
          v.normal.length === v.list.length &&
          v.normal.every((i) => v.list.includes(i))))
    )
      return v;
  } catch {}
  return fresh;
}
const time = (n: number) =>
  Math.floor(n / 60) + ":" + String(Math.floor(n % 60)).padStart(2, "0");
function shuffled(list: number[], now: number) {
  const tail = list.filter((i) => i !== now);
  for (let i = tail.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [tail[i], tail[j]] = [tail[j], tail[i]];
  }
  if (tail.length > 1 && tail[0] === list[list.indexOf(now) + 1])
    tail.push(tail.shift()!);
  return [now, ...tail];
}

export default function Player() {
  const [session, setSession] = useState(initial);
  const [media, setMedia] = useState<{ audio: string; cover: string }[]>([]);
  const [failed, fail] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [elapsed, setTime] = useState(0);
  const [showQueue, setQueue] = useState(false);
  const [browse, setBrowse] = useState(false);
  const [menu, setMenu] = useState<number | null>(null);
  const [message, say] = useState("");
  const [speed, setSpeed] = useState(1);
  const audio = useRef<HTMLAudioElement>(null);
  const start = useRef<number | null>(null);
  const close = useRef<HTMLButtonElement>(null);
  const opener = useRef<HTMLButtonElement | null>(null);
  const version = useRef(0);
  const { current, list, normal, repeat, saved, name } = session;
  const track = samples[current],
    liked = saved.includes(current),
    index = list.indexOf(current);
  const duration = track.seconds;
  useEffect(() => {
    let live = true;
    let owned: string[] = [];
    getMedia()
      .then((m) => {
        if (!live) {
          m.forEach((i) => {
            URL.revokeObjectURL(i.cover);
            URL.revokeObjectURL(i.audio);
          });
          return;
        }
        owned = m.flatMap((i) => [i.audio, i.cover]);
        setMedia(m);
      })
      .catch(() => {
        if (live) fail(true);
      });
    return () => {
      live = false;
      owned.forEach((u) => URL.revokeObjectURL(u));
    };
  }, []);
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(session));
    } catch {}
  }, [session]);
  useEffect(() => {
    if (!message) return;
    const id = window.setTimeout(() => say(""), 2300);
    return () => window.clearTimeout(id);
  }, [message]);
  useEffect(() => {
    if (menu === null) return;
    close.current?.focus();
    const listener = (e: KeyboardEvent) => {
      if (e.key === "Escape") setMenu(null);
    };
    window.addEventListener("keydown", listener);
    return () => {
      window.removeEventListener("keydown", listener);
      opener.current?.focus();
    };
  }, [menu]);
  function play(id: number, tracks?: Session) {
    setMenu(null);
    const node = audio.current;
    if (!node || !media[id]) return;
    const action = ++version.current;
    if (tracks) setSession({ ...tracks, current: id });
    else setSession((prev) => ({ ...prev, current: id }));
    if (node.src !== media[id].audio) {
      node.src = media[id].audio;
      setTime(0);
    } else {
      node.currentTime = 0;
      setTime(0);
    }
    node.playbackRate = speed;
    node.play().catch(() => {
      if (action === version.current) say("Tap play to try again.");
    });
  }
  function toggle() {
    const node = audio.current;
    if (!node) return;
    if (!node.paused) {
      version.current++;
      node.pause();
    } else if (node.src !== media[current].audio) play(current);
    else {
      node.playbackRate = speed;
      node.play().catch(() => say("Tap play to try again."));
    }
  }
  function can(d: number) {
    return (
      (index + d >= 0 && index + d < list.length) ||
      (repeat === 1 && list.length > 1)
    );
  }
  function move(d: number, ended = false) {
    if (ended && (repeat === 2 || (repeat === 1 && list.length === 1)))
      return play(current);
    if (can(d)) return play(list[(index + d + list.length) % list.length]);
    if (ended) {
      setPlaying(false);
      setTime(0);
      if (audio.current) audio.current.currentTime = 0;
    }
  }
  function selectSet(n: number) {
    const chosen = collections[n];
    if (!chosen) return;
    play(chosen.ids[0], {
      ...session,
      name: chosen.name,
      normal: null,
      list: chosen.ids,
    });
    setBrowse(false);
  }
  function changeOrder(
    id: number,
    kind: "next" | "last" | "remove" | "up" | "down",
  ) {
    setMenu(null);
    if (id === current) return;
    const edit = (from: number[]) => {
      const out = from.filter((i) => i !== id);
      if (kind === "remove") return out;
      if (kind === "next") out.splice(out.indexOf(current) + 1, 0, id);
      else if (kind === "last") out.push(id);
      else
        out.splice(
          Math.max(0, from.indexOf(id) + (kind === "up" ? -1 : 1)),
          0,
          id,
        );
      return out;
    };
    const next = edit(list);
    setSession({
      ...session,
      name: "Your queue",
      list: next,
      normal:
        normal && next.length > 1 && kind !== "up" && kind !== "down"
          ? edit(normal)
          : null,
    });
    say(
      {
        next: "Playing next",
        last: "Added to queue",
        remove: "Removed",
        up: "Moved up",
        down: "Moved down",
      }[kind] +
        " · " +
        samples[id].title,
    );
  }
  function item(id: number) {
    const s = samples[id];
    return (
      <div key={id} className={styles.item} data-active={id === current}>
        <button
          className={styles.select}
          onClick={() => {
            if (id === current) toggle();
            else if (!list.includes(id))
              play(id, {
                ...session,
                name: "All samples",
                list: collections[2].ids,
                normal: null,
              });
            else play(id);
          }}
        >
          <img alt="" src={media[id].cover} />
          <span>
            <b>{s.title}</b>
            <small>{s.artist}</small>
          </span>
        </button>
        {id === current ? (
          <button
            className={styles.icon}
            aria-label={playing ? "Pause current" : "Play current"}
            onClick={toggle}
          >
            {playing ? (
              <Pause size={19} fill="currentColor" />
            ) : (
              <Play size={19} fill="currentColor" />
            )}
          </button>
        ) : (
          <button
            className={styles.icon}
            aria-label={"Options for " + s.title}
            onClick={(e) => {
              opener.current = e.currentTarget;
              setMenu(id);
            }}
          >
            <MoreHorizontal size={22} />
          </button>
        )}
      </div>
    );
  }
  if (failed || !media.length)
    return (
      <div className={styles.loading}>
        <AudioLines size={42} />
        {failed ? "Couldn’t load the samples." : "Loading Sidewave…"}
        {failed && (
          <button onClick={() => window.location.reload()}>Reload</button>
        )}
      </div>
    );
  return (
    <main className={styles.page}>
      <title>Sidewave · Player</title>
      <audio
        ref={audio}
        onPlay={() => setPlaying(true)}
        onPause={() => setPlaying(false)}
        onTimeUpdate={(e) => setTime(e.currentTarget.currentTime)}
        onEnded={() => move(1, true)}
      />
      <header className={styles.header}>
        <div>
          <AudioLines size={28} strokeWidth={2.7} />
          Sidewave<span>Player preview</span>
        </div>
        {location.protocol !== "file:" &&
          !location.pathname.endsWith("/floot/player.html") && (
            <a href="/__dev/phase11">
              Project files <ArrowUpRight size={16} />
            </a>
          )}
      </header>
      <div className={styles.workspace} data-queue={showQueue}>
        <section
          aria-label="Now playing"
          className={styles.player}
          style={{
            background:
              "linear-gradient(180deg," +
              track.tint +
              " 0%,#1e1b21 66%,#141215 100%)",
          }}
        >
          <div className={styles.row}>
            <button
              onClick={() => {
                const n =
                  speed === 1
                    ? 1.5
                    : speed === 1.5
                      ? 2
                      : speed === 2
                        ? 0.75
                        : 1;
                setSpeed(n);
                if (audio.current) audio.current.playbackRate = n;
              }}
              className={styles.speed}
              aria-label="Playback speed"
            >
              {speed}×
            </button>
            <div className={styles.from}>
              <small>PLAYING FROM</small>
              <b>{name}</b>
            </div>
            <button
              className={styles.icon}
              aria-label="Open queue"
              onClick={() => {
                setBrowse(false);
                setQueue(true);
                document.getElementById("queue-heading")?.focus();
              }}
            >
              <ListMusic size={24} />
            </button>
          </div>
          <div
            className={styles.disc}
            onTouchStart={(e) => {
              start.current = e.touches[0].clientX;
            }}
            onTouchEnd={(e) => {
              if (start.current !== null) {
                const x = e.changedTouches[0].clientX - start.current;
                if (Math.abs(x) > 65) move(x < 0 ? 1 : -1);
                start.current = null;
              }
            }}
          >
            <img
              key={current}
              src={media[current].cover}
              alt={track.title + " cover"}
              draggable={false}
            />
          </div>
          <div className={styles.row}>
            <div className={styles.title}>
              <h1>{track.title}</h1>
              <p>{track.artist}</p>
            </div>
            <button
              className={styles.icon}
              data-on={liked}
              aria-label={liked ? "Remove from saved" : "Save sample"}
              onClick={() =>
                setSession({
                  ...session,
                  saved: liked
                    ? saved.filter((i) => i !== current)
                    : [...saved, current],
                })
              }
            >
              {liked ? <CheckCircle2 size={30} /> : <CirclePlus size={30} />}
            </button>
          </div>
          <input
            aria-label="Sample position"
            type="range"
            min={0}
            max={duration}
            step=".01"
            value={Math.min(elapsed, duration)}
            style={{
              background:
                "linear-gradient(to right,white " +
                Math.min(100, (100 * elapsed) / duration) +
                "%,#ffffff40 0)",
            }}
            onChange={(e) => {
              const a = audio.current;
              if (a) {
                if (!a.src) a.src = media[current].audio;
                a.currentTime = Number(e.target.value);
                setTime(a.currentTime);
              }
            }}
          />
          <div className={styles.times}>
            <span>{time(elapsed)}</span>
            <span>−{time(Math.max(0, duration - elapsed))}</span>
          </div>
          <div className={styles.transport}>
            <button
              className={styles.icon}
              disabled={list.length < 2}
              data-on={!!normal}
              aria-label={normal ? "Turn off shuffle" : "Shuffle"}
              aria-pressed={!!normal}
              onClick={() =>
                setSession({
                  ...session,
                  normal: normal ? null : list,
                  list: normal || shuffled(list, current),
                })
              }
            >
              <Shuffle size={23} />
            </button>
            <button
              className={styles.icon}
              disabled={!can(-1)}
              onClick={() => move(-1)}
              aria-label="Previous"
            >
              <SkipBack size={29} fill="currentColor" />
            </button>
            <button
              className={styles.play}
              aria-label={playing ? "Pause" : "Play"}
              onClick={toggle}
            >
              {playing ? (
                <Pause size={29} fill="currentColor" />
              ) : (
                <Play size={32} fill="currentColor" />
              )}
            </button>
            <button
              className={styles.icon}
              disabled={!can(1)}
              onClick={() => move(1)}
              aria-label="Next"
            >
              <SkipForward size={29} fill="currentColor" />
            </button>
            <button
              className={styles.icon}
              data-on={repeat !== 0}
              aria-label={["Repeat off", "Repeat all", "Repeat one"][repeat]}
              onClick={() =>
                setSession({ ...session, repeat: (repeat + 1) % 3 })
              }
            >
              {repeat === 2 ? <Repeat1 size={23} /> : <Repeat size={23} />}
            </button>
          </div>
        </section>
        <aside className={styles.side} aria-label="Queue">
          <div className={styles.switch}>
            <button
              id="queue-heading"
              aria-pressed={!browse}
              onClick={() => setBrowse(false)}
            >
              Queue
            </button>
            <button aria-pressed={browse} onClick={() => setBrowse(true)}>
              All samples
            </button>
            <button
              className={styles.collapse}
              aria-label="Close queue"
              onClick={() => setQueue(false)}
            >
              <ChevronDown />
            </button>
          </div>
          <div className={styles.mix}>
            <span>Playlist</span>
            <select
              aria-label="Playlist"
              value={name}
              onChange={(e) => selectSet(e.target.selectedIndex)}
            >
              {collections.map((c) => (
                <option value={c.name} key={c.name}>
                  {c.name}
                </option>
              ))}
              {name === "Your queue" && (
                <option disabled value={name}>
                  Your queue
                </option>
              )}
            </select>
          </div>
          <div className={styles.scroller} key={String(browse) + name}>
            {!browse ? (
              <>
                <h2>Now playing</h2>
                {item(current)}
                <h2>Up next</h2>
                {repeat === 2 && <p>This sample will repeat.</p>}
                {list.slice(index + 1).map(item)}
                {index === list.length - 1 && repeat !== 2 && (
                  <p>
                    {repeat === 1
                      ? "Repeats from " + samples[list[0]].title
                      : "You’re at the end of the queue."}
                  </p>
                )}
                {index > 0 && (
                  <>
                    <h2>Earlier in queue</h2>
                    {list.slice(0, index).map(item)}
                  </>
                )}
              </>
            ) : (
              <>
                <h2>All samples</h2>
                {samples.map((_, i) => item(i))}
              </>
            )}
          </div>
        </aside>
      </div>
      {message && (
        <div role="status" className={styles.toast}>
          {message}
        </div>
      )}
      {menu !== null && (
        <div className={styles.shade} onClick={() => setMenu(null)}>
          <div
            className={styles.menu}
            role="dialog"
            aria-label="Track options"
            aria-modal="true"
            onClick={(e) => e.stopPropagation()}
            onKeyDown={(e) => {
              if (e.key !== "Tab") return;
              const buttons = Array.from(
                e.currentTarget.querySelectorAll("button"),
              );
              if (e.shiftKey && e.target === buttons[0]) {
                e.preventDefault();
                buttons.at(-1)?.focus();
              }
              if (!e.shiftKey && e.target === buttons.at(-1)) {
                e.preventDefault();
                buttons[0].focus();
              }
            }}
          >
            <div className={styles.row}>
              <img src={media[menu].cover} alt="" />
              <strong>{samples[menu].title}</strong>
              <button
                className={styles.icon}
                ref={close}
                aria-label="Close"
                onClick={() => setMenu(null)}
              >
                <X size={20} />
              </button>
            </div>
            <button onClick={() => changeOrder(menu, "next")}>
              <ListStart />
              Play next
            </button>
            <button onClick={() => changeOrder(menu, "last")}>
              <ListPlus />
              Add to queue
            </button>
            {list.includes(menu) && (
              <>
                {list.indexOf(menu) > 0 && (
                  <button onClick={() => changeOrder(menu, "up")}>
                    <ArrowUp />
                    Move up
                  </button>
                )}
                {list.indexOf(menu) < list.length - 1 && (
                  <button onClick={() => changeOrder(menu, "down")}>
                    <ArrowDown />
                    Move down
                  </button>
                )}
                <button onClick={() => changeOrder(menu, "remove")}>
                  <Trash2 />
                  Remove from queue
                </button>
              </>
            )}
          </div>
        </div>
      )}
    </main>
  );
}
