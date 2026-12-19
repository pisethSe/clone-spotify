import { useEffect, useRef, useState } from "react";
import {
  ArrowLeft,
  AudioLines,
  ArrowRight,
  Check,
  Ellipsis,
  Headphones,
  Heart,
  Pause,
  Play,
  Radio,
  RefreshCw,
  SkipForward,
  SlidersHorizontal,
  ThumbsDown,
  ThumbsUp,
  X,
  EyeOff,
} from "lucide-react";
import { getMedia, samples } from "../endpoints/__dev/player_GET.schema";
import s from "./__dev.radio.module.css";

const styles = [
  "Dream pop",
  "Indie folk",
  "Electronic",
  "R&B",
  "Hip-hop",
  "Ambient",
  "Alt rock",
  "Jazz",
];
const groups: Record<string, number[]> = {
  Focus: [5, 7, 2],
  Unwind: [3, 0, 1, 5],
  Energy: [6, 4, 2],
  "Late night": [7, 3, 4, 0],
};
const tabs = ["For you", "Artists", "Moods", "Genres"];
const modes = ["Balanced", "More discovery", "More familiar"];
const key = "sidewave-guest-discovery18";
type Prefs = {
  feedback: Record<number, number>;
  saved: number[];
  played: Record<number, number>;
  history: boolean;
  mode: number;
  week: number;
  mix: number[];
};
type List = {
  title: string;
  ids: number[];
  weekly?: boolean;
  anchor?: boolean;
};
const ids = samples.map((_, i) => i);
const blank: Prefs = {
  feedback: {},
  saved: [2, 0],
  played: {},
  history: true,
  mode: 0,
  week: 0,
  mix: [],
};
function restore(): Prefs {
  try {
    return { ...blank, ...JSON.parse(localStorage.getItem(key) || "{}") };
  } catch {
    return blank;
  }
}
function week() {
  const d = new Date();
  return Math.floor(
    (Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) -
      Date.UTC(1970, 0, 5)) /
      604800000,
  );
}
const link = (a: number, b: number) =>
  Object.values(groups).filter((g) => g.includes(a) && g.includes(b)).length;
function rank(p: Prefs) {
  const active = ids.filter((i) => p.feedback[i] !== -2);
  const known = (i: number) =>
    p.history && p.played[i] > Date.now() - 28 * 86400000;
  const score = (i: number) => {
    const familiar = known(i) || p.saved.includes(i);
    const affinity = active.reduce(
      (n, j) =>
        n +
        (j === i
          ? 0
          : link(i, j) *
            (p.feedback[j]
              ? 10 * p.feedback[j]
              : p.saved.includes(j)
                ? 3
                : known(j)
                  ? 2
                  : 0)),
      0,
    );
    return (
      150 * (p.feedback[i] || 0) +
      (p.saved.includes(i) ? 14 : 0) +
      (known(i) ? 9 : 0) +
      affinity +
      (familiar ? [0, -65, 40][p.mode] : 0) -
      ((i + 8 - (week() % 8)) % 8) / 10
    );
  };
  return active.sort((a, b) => score(b) - score(a));
}
function weekly(p: Prefs) {
  const all = rank(p);
  const pool = all.filter((i) => p.feedback[i] !== -1);
  const fresh = pool.filter(
    (i) =>
      !p.saved.includes(i) &&
      !(p.history && p.played[i] > Date.now() - 28 * 86400000),
  );
  const selection = fresh.length > 1 ? fresh : pool;
  const surprise = selection.length
    ? [selection[week() % selection.length]]
    : [];
  return Array.from(
    new Set([
      ...pool.filter((i) => p.feedback[i] === 1),
      ...surprise,
      ...fresh.slice(0, [2, 4, 1][p.mode]),
      ...all,
    ]),
  ).slice(0, 5);
}
export default function Discovery() {
  const [prefs, setPrefs] = useState(() => {
    const p = restore();
    return p.week === week() ? p : { ...p, week: week(), mix: weekly(p) };
  });
  const [media, setMedia] = useState<Awaited<ReturnType<typeof getMedia>>>([]);
  const [error, setError] = useState("");
  const [tab, setTab] = useState(0);
  const [station, open] = useState<List | null>(null);
  const [menu, show] = useState<number | null>(null);
  const [tuning, tune] = useState(false);
  const [queue, select] = useState<number[]>([]);
  const [current, setCurrent] = useState(-1);
  const [playing, setPlaying] = useState(false);
  const [progress, setProgress] = useState(0);
  const audio = useRef<HTMLAudioElement>(null);
  const modal = useRef<HTMLDialogElement>(null);
  const local =
    location.pathname.endsWith("/floot/radio.html") ||
    location.protocol === "file:";
  useEffect(() => {
    let stale = false;
    getMedia()
      .then((m) => {
        if (!stale) setMedia(m);
        else
          m.forEach((t) => {
            URL.revokeObjectURL(t.audio);
            URL.revokeObjectURL(t.cover);
          });
      })
      .catch(() => setError("Samples unavailable. Reload the page to retry."));
    return () => {
      stale = true;
    };
  }, []);
  useEffect(
    () => () => {
      media.forEach((t) => {
        URL.revokeObjectURL(t.audio);
        URL.revokeObjectURL(t.cover);
      });
    },
    [media],
  );
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(prefs));
    } catch {
      setError("Changes will last until you close this tab.");
    }
  }, [prefs]);
  useEffect(() => {
    if (menu !== null || tuning) modal.current?.showModal();
    else modal.current?.close();
  }, [menu, tuning]);
  const close = () => {
    show(null);
    tune(false);
  };
  const ranked = rank(prefs);
  const mix: List = { title: "Discover Weekly", ids: prefs.mix, weekly: true };
  const now = station?.weekly ? mix : station;
  const order = now?.ids ?? ranked;
  const visible = order.filter((i) => ranked.includes(i));
  const art = (i: number) =>
    media[i] ? (
      <img src={media[i].cover} alt="" />
    ) : (
      <span className={s.skeleton} />
    );
  const collage = (list: number[]) => (
    <span className={s.collage}>
      {[0, 1, 2, 3].map((k) => (
        <span key={k}>{art(list[k % list.length])}</span>
      ))}
    </span>
  );
  function change(delta: Partial<Prefs>) {
    const p = { ...prefs, ...delta, week: week() };
    setPrefs({ ...p, mix: weekly(p) });
  }
  function feedback(i: number, v: number) {
    change({
      feedback: { ...prefs.feedback, [i]: prefs.feedback[i] === v ? 0 : v },
    });
    if (station?.anchor && station.ids[0] === i && v === -2) open(null);
    close();
  }
  function visit(list: List | null) {
    open(list);
    close();
    window.scrollTo(0, 0);
  }
  function radio(i: number, label: string) {
    const related = ranked
      .filter((j) => j !== i)
      .sort((a, b) => link(i, b) - link(i, a));
    visit({ title: label + " Radio", ids: [i, ...related], anchor: true });
  }
  function shuffle() {
    if (!now) return;
    const anchor = now.anchor ? 1 : 0;
    const rest = now.ids.slice(anchor);
    open({
      ...now,
      ids: [...now.ids.slice(0, anchor), ...rest.slice(1), rest[0]],
    });
  }
  async function start(i: number, list: number[], force = false) {
    const a = audio.current;
    if (!a || !media[i]) return;
    if (!force && i === current && !a.paused) {
      a.pause();
      return;
    }
    if (force || i !== current) {
      a.src = media[i].audio;
      setProgress(0);
    }
    select(list);
    setCurrent(i);
    try {
      await a.play();
      if (a.src === media[i].audio)
        setPrefs((p) => ({ ...p, played: { ...p.played, [i]: Date.now() } }));
    } catch (e) {
      if ((e as Error).name !== "AbortError")
        setError("Tap a song to try playback again.");
    }
  }
  const next = () => {
    const i = queue[queue.indexOf(current) + 1];
    if (i !== undefined) void start(i, queue, true);
    else setPlaying(false);
  };
  const hidden = ids.filter((i) => prefs.feedback[i] === -2);
  const more = (i: number) => prefs.feedback[i] === 1;
  const less = (i: number) => prefs.feedback[i] === -1;
  const reason = (i: number) =>
    more(i)
      ? "You asked for more like this"
      : less(i)
        ? "You asked for less like this"
        : prefs.saved.includes(i)
          ? "Saved to your library"
          : prefs.history && prefs.played[i] > Date.now() - 28 * 86400000
            ? "Recently played"
            : styles[i];
  const same = queue.join(",") === visible.join(",");
  const pick = now ? visible : prefs.mix;
  const active = playing && queue.join(",") === pick.join(",");
  return (
    <div className={s.page}>
      <audio
        ref={audio}
        onPause={() => setPlaying(false)}
        onPlay={() => setPlaying(true)}
        onEnded={next}
        onTimeUpdate={(e) =>
          setProgress(
            e.currentTarget.currentTime / (e.currentTarget.duration || 1),
          )
        }
      />
      <header>
        <span className={s.brand}>
          <AudioLines />
          Sidewave
        </span>
        <span>Guest preview</span>
        {!local && (
          <a href="/__dev/phase18">
            Project files <ArrowRight size={15} />
          </a>
        )}
      </header>
      <main>
        <div className={s.heading}>
          {now && (
            <button aria-label="Back" onClick={() => visit(null)}>
              <ArrowLeft />
            </button>
          )}
          <h1>
            {now
              ? now.weekly
                ? "Discover Weekly"
                : now.title
              : "Made for you"}
          </h1>
          <button
            aria-label="Tune recommendations"
            title="Tune recommendations"
            onClick={() => tune(true)}
          >
            <SlidersHorizontal size={21} />
          </button>
        </div>
        {!now && (
          <nav>
            {tabs.map((t, i) => (
              <button
                key={t}
                aria-pressed={tab === i}
                onClick={() => setTab(i)}
              >
                {t}
              </button>
            ))}
          </nav>
        )}
        {error && <p role="alert">{error}</p>}
        {!visible.length ? (
          <div className={s.empty}>
            <Radio size={50} />
            <h2>No picks available</h2>
            <button
              onClick={() => {
                change({ feedback: {} });
                visit(null);
              }}
            >
              Restore recommendations
            </button>
          </div>
        ) : now || tab === 0 ? (
          <div className={s.split}>
            <div className={s.hero}>
              <button
                className={s.heroLink}
                onClick={() => (now ? start(pick[0], pick) : visit(mix))}
                disabled={!!now && !media.length}
              >
                {now && !now.weekly ? (
                  <span className={s.single}>{art(pick[0])}</span>
                ) : (
                  collage(pick)
                )}
                <span>
                  <small>
                    <Headphones size={15} />
                    {now && !now.weekly ? "PERSONAL RADIO" : "WEEKLY MIX"}
                  </small>
                  <strong>{now?.title ?? "Discover Weekly"}</strong>
                  <span>
                    {pick.length} songs ·{" "}
                    {now && !now.weekly ? "For your taste" : "New every Monday"}
                  </span>
                </span>
              </button>
              <div className={s.actions}>
                <button
                  aria-label={active ? "Pause mix" : "Play mix"}
                  className={s.play}
                  disabled={!media.length}
                  onClick={() =>
                    start(
                      queue.join(",") === pick.join(",") ? current : pick[0],
                      pick,
                    )
                  }
                >
                  {active ? (
                    <Pause fill="currentColor" />
                  ) : (
                    <Play fill="currentColor" />
                  )}
                </button>
                {!now ? (
                  <button onClick={() => visit(mix)}>
                    Open mix <ArrowRight size={18} />
                  </button>
                ) : now.weekly ? (
                  <button onClick={() => tune(true)}>
                    Tune mix <SlidersHorizontal size={17} />
                  </button>
                ) : (
                  visible.length > (now.anchor ? 2 : 1) && (
                    <button onClick={shuffle}>
                      New selection <RefreshCw size={17} />
                    </button>
                  )
                )}
              </div>
            </div>
            <section>
              <h2>{now ? "In this mix" : "Songs for you"}</h2>
              {visible.map((i) => (
                <div key={i} className={s.row}>
                  <button
                    className={s.track}
                    disabled={!media.length}
                    aria-label={"Play " + samples[i].title}
                    onClick={() => start(i, visible)}
                  >
                    {art(i)}
                    <span>
                      <b className={i === current ? s.accent : ""}>
                        {samples[i].title}
                      </b>
                      <span>
                        {samples[i].artist} · {reason(i)}
                      </span>
                    </span>
                    {i === current && playing && same && (
                      <AudioLines size={19} />
                    )}
                  </button>
                  <button
                    aria-label={"Recommendations for " + samples[i].title}
                    onClick={() => show(i)}
                  >
                    {more(i) ? (
                      <ThumbsUp size={19} />
                    ) : less(i) ? (
                      <ThumbsDown size={19} />
                    ) : (
                      <Ellipsis size={21} />
                    )}
                  </button>
                </div>
              ))}
            </section>
          </div>
        ) : (
          <div className={s.grid}>
            {tab === 2
              ? Object.entries(groups).map(([title, g]) => {
                  const list = ranked.filter((i) => g.includes(i));
                  return (
                    list.length > 0 && (
                      <button
                        key={title}
                        onClick={() =>
                          visit({ title: title + " Mix", ids: list })
                        }
                        style={{ backgroundColor: samples[list[0]].tint }}
                      >
                        {collage(list)}
                        <span>
                          <b>{title}</b>
                          <span>{list.length} songs</span>
                        </span>
                        <ArrowRight />
                      </button>
                    )
                  );
                })
              : ranked.map((i) => (
                  <button
                    key={i}
                    onClick={() =>
                      radio(i, tab === 1 ? samples[i].artist : styles[i])
                    }
                    style={{ backgroundColor: samples[i].tint + "99" }}
                  >
                    {art(i)}
                    <span>
                      <b>{tab === 1 ? samples[i].artist : styles[i]}</b>
                      <span>
                        {tab === 1 ? "Artist radio" : samples[i].artist}
                      </span>
                    </span>
                    <Radio />
                  </button>
                ))}
          </div>
        )}
      </main>
      {current >= 0 && (
        <div className={s.dock}>
          <div>
            {art(current)}
            <span>
              <b>{samples[current].title}</b>
              <span>{samples[current].artist}</span>
            </span>
            <button
              aria-label={playing ? "Pause" : "Resume"}
              onClick={() => start(current, queue)}
            >
              {playing ? (
                <Pause fill="currentColor" />
              ) : (
                <Play fill="currentColor" />
              )}
            </button>
            <button
              aria-label="Next song"
              disabled={queue.at(-1) === current}
              onClick={next}
            >
              <SkipForward />
            </button>
          </div>
          <progress value={progress} max="1" aria-label="Playback progress" />
        </div>
      )}
      <dialog
        ref={modal}
        onCancel={close}
        onClick={(e) => {
          if (e.target === modal.current) close();
        }}
      >
        <div>
          <div className={s.heading}>
            <h2>
              {tuning
                ? "Tune recommendations"
                : menu === null
                  ? ""
                  : samples[menu].title}
            </h2>
            <button onClick={close} aria-label="Close">
              <X size={21} />
            </button>
          </div>
          {menu !== null && (
            <>
              <button onClick={() => feedback(menu, 1)}>
                <ThumbsUp />
                {more(menu) ? "Undo more like this" : "More like this"}
              </button>
              <button onClick={() => feedback(menu, -1)}>
                <ThumbsDown />
                {less(menu) ? "Undo less like this" : "Less like this"}
              </button>
              <button onClick={() => feedback(menu, -2)}>
                <EyeOff />
                Hide recommendation
              </button>
              <button
                onClick={() => {
                  change({
                    saved: prefs.saved.includes(menu)
                      ? prefs.saved.filter((i) => i !== menu)
                      : [...prefs.saved, menu],
                  });
                  close();
                }}
              >
                <Heart />
                {prefs.saved.includes(menu)
                  ? "Remove from library"
                  : "Save to library"}
              </button>
              <button onClick={() => radio(menu, samples[menu].title)}>
                <Radio />
                Song radio
              </button>
              <button onClick={() => radio(menu, samples[menu].artist)}>
                <AudioLines />
                Artist radio
              </button>
            </>
          )}
          {tuning && (
            <>
              <p>Your mix</p>
              {modes.map((m, i) => (
                <button
                  key={m}
                  aria-pressed={prefs.mode === i}
                  onClick={() => change({ mode: i })}
                >
                  {m}
                  {prefs.mode === i && <Check />}
                </button>
              ))}
              <label>
                Use listening history{" "}
                <input
                  type="checkbox"
                  checked={prefs.history}
                  onChange={(e) => change({ history: e.target.checked })}
                />
              </label>
              {hidden.map((i) => (
                <button key={i} onClick={() => feedback(i, -2)}>
                  Restore {samples[i].title}
                </button>
              ))}
              <p>Guest choices stay in this browser.</p>
              <button
                onClick={() => {
                  change({
                    history: true,
                    mode: 0,
                    feedback: Object.fromEntries(hidden.map((i) => [i, -2])),
                  });
                  close();
                }}
              >
                Reset preferences
              </button>
            </>
          )}
        </div>
      </dialog>
    </div>
  );
}
