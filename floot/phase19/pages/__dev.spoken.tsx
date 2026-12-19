import { useState, useRef, useEffect } from "react";
import {
  AudioLines,
  ArrowLeft,
  ArrowRight,
  Check,
  CirclePlus,
  Play,
  Pause,
  Bookmark,
  BookmarkPlus,
  ChevronRight,
  Headphones,
  Moon,
  RotateCcw,
  RotateCw,
  X,
  BookOpen,
} from "lucide-react";
import {
  series,
  getSamples,
  local,
  type Clip,
  type Series,
} from "../endpoints/__dev/spoken_GET.schema";
import s from "./__dev.spoken.module.css";
const key = "sidewave-spoken-demo-v1";
const all = series.flatMap((b) => b.chapters);
const get = (id: string) => all.find((t) => t.id === id) ?? all[0];
const parent = (t: Clip) => series.find((b) => b.chapters.includes(t))!;
const clock = (secs: number) =>
  Math.floor(secs / 60) + ":" + String(Math.floor(secs % 60)).padStart(2, "0");
type Moment = { id: string; seconds: number };
type State = {
  id: string;
  marks: Moment[];
  saved: string[];
  positions: Record<string, number>;
  rate: number;
};
function read(): State {
  try {
    const raw = localStorage.getItem(key);
    if (raw) return JSON.parse(raw);
  } catch {}
  return { id: all[0].id, marks: [], saved: [], positions: {}, rate: 1 };
}
const tabs = ["Explore", "Following", "Saved", "Bookmarks"];
export default function Listen() {
  const [data, update] = useState(read);
  const [media, setMedia] = useState<Record<string, string>>({});
  const [tab, select] = useState(0),
    [detail, view] = useState<Series | null>(null);
  const [active, setActive] = useState(false),
    [time, seekTo] = useState(data.positions[data.id] || 0);
  const [timer, plan] = useState(0);
  const [error, report] = useState("");
  const [transcript, expand] = useState(false);
  const audio = useRef<HTMLAudioElement>(null);
  const ref = useRef<HTMLDivElement>(null);
  const pending = useRef(0);
  const t = get(data.id),
    b = parent(t);
  const length = t.ms / 1000;
  const saved = (id: string) => data.saved.includes(id);
  function save(id: string) {
    update((d) => ({
      ...d,
      saved: d.saved.includes(id)
        ? d.saved.filter((x) => x !== id)
        : [id, ...d.saved],
    }));
  }
  useEffect(() => {
    let closed = false;
    let urls: Record<string, string> = {};
    function dispose() {
      Object.values(urls).forEach((u) => {
        if (u.startsWith("blob:")) URL.revokeObjectURL(u);
      });
    }
    getSamples()
      .then((x) => {
        urls = x;
        if (closed) dispose();
        else setMedia(x);
      })
      .catch(() => report("Could not load the samples. Please reload."));
    return () => {
      closed = true;
      dispose();
    };
  }, []);
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(data));
    } catch {
      report("Changes will only last for this visit.");
    }
  }, [data]);
  useEffect(() => {
    if (timer < 1) return;
    const id = setTimeout(() => {
      audio.current?.pause();
      plan(0);
    }, timer * 60000);
    return () => clearTimeout(id);
  }, [timer]);
  function image(item: Series) {
    return media[item.id] ? (
      <img alt="" src={media[item.id]} />
    ) : (
      <span className={s.placeholder} />
    );
  }
  function position(at: number) {
    const clamped = Math.max(0, Math.min(at, length - 0.1));
    if (audio.current?.getAttribute("src")) audio.current.currentTime = clamped;
    seekTo(clamped);
    update((d) => ({ ...d, positions: { ...d.positions, [t.id]: clamped } }));
  }
  function moveTo(list: Series | null) {
    view(list);
    window.scrollTo({ top: 0 });
  }
  async function play(item: Clip, at?: number) {
    const a = audio.current;
    if (!a || !media[item.id]) return;
    const token = ++pending.current;
    if (t === item && !a.paused && at === undefined) {
      a.pause();
      return;
    }
    const start = at ?? (item === t ? time : (data.positions[item.id] ?? 0));
    report("");
    if (a.getAttribute("src") !== media[item.id]) a.src = media[item.id];
    a.currentTime = Math.min(item.ms / 1000 - 0.1, start);
    a.playbackRate = data.rate;
    seekTo(start);
    update((d) => ({ ...d, id: item.id }));
    try {
      await a.play();
    } catch (e) {
      if (pending.current === token && (e as Error).name !== "AbortError")
        report("Tap play to start the sample.");
    }
  }
  function ended() {
    update((d) => ({ ...d, positions: { ...d.positions, [t.id]: 0 } }));
    seekTo(0);
    if (timer === -1) {
      plan(0);
      return;
    }
    const next = b.chapters[t.index];
    if (next && b.book) void play(next, 0);
    else plan(0);
  }
  function rate(v: number) {
    if (audio.current) audio.current.playbackRate = v;
    update((d) => ({ ...d, rate: v }));
  }
  const marked = data.marks.some(
    (x) => x.id === t.id && x.seconds === Math.floor(time),
  );
  function bookmark() {
    const secs = Math.floor(time);
    update((d) => ({
      ...d,
      marks: marked
        ? d.marks.filter((x) => x.id !== t.id || x.seconds !== secs)
        : [{ id: t.id, seconds: secs }, ...d.marks].slice(0, 100),
    }));
  }
  const clips = (items: Clip[]) =>
    items.map((item) => (
      <div className={s.row} key={item.id}>
        <button
          className={s.name}
          disabled={!media[item.id]}
          onClick={() => play(item)}
        >
          {image(parent(item))}
          <span>
            <b>{item.title}</b>
            <small>
              {parent(item).book ? "Chapter " + item.index : parent(item).title}{" "}
              · {clock(item.ms / 1000)}
            </small>
          </span>
          {item === t && active ? <Pause /> : <Play />}
        </button>
        <button
          aria-label={(saved(item.id) ? "Unsave " : "Save ") + item.title}
          onClick={() => save(item.id)}
        >
          <Bookmark size={19} fill={saved(item.id) ? "currentColor" : "none"} />
        </button>
      </div>
    ));
  const shows = (items: Series[]) =>
    items.map((item) => (
      <div key={item.id} className={s.row}>
        <button className={s.name} onClick={() => moveTo(item)}>
          {image(item)}
          <span>
            <b>{item.title}</b>
            <small>
              {item.genre} · {item.author}
            </small>
          </span>
          <ChevronRight size={20} />
        </button>
        <button
          aria-label={
            (saved(item.id)
              ? item.book
                ? "Unsave "
                : "Unfollow "
              : item.book
                ? "Save "
                : "Follow ") + item.title
          }
          onClick={() => save(item.id)}
        >
          {saved(item.id) ? <Check /> : <CirclePlus size={21} />}
        </button>
      </div>
    ));
  const bookmarks = (items: Moment[]) =>
    items.map((m) => (
      <div key={m.id + m.seconds} className={s.row}>
        <button className={s.name} onClick={() => play(get(m.id), m.seconds)}>
          {image(parent(get(m.id)))}
          <span>
            <b>{get(m.id).title}</b>
            <small>
              {clock(m.seconds)} · {parent(get(m.id)).title}
            </small>
          </span>
          <Play size={18} />
        </button>
        <button
          aria-label="Remove bookmark"
          onClick={() =>
            update((d) => ({ ...d, marks: d.marks.filter((x) => x !== m) }))
          }
        >
          <X size={18} />
        </button>
      </div>
    ));
  const owns = series.filter((x) => x.book && saved(x.id)),
    following = series.filter((x) => !x.book && saved(x.id)),
    library = all.filter((x) => saved(x.id));
  return (
    <div className={s.page}>
      <audio
        ref={audio}
        onEnded={ended}
        onTimeUpdate={(e) => {
          const a = e.currentTarget;
          if (a.ended || a.getAttribute("src") !== media[t.id]) return;
          const x = a.currentTime;
          seekTo(x);
          if (Math.abs(x - (data.positions[t.id] || 0)) >= 0.45)
            update((d) => ({ ...d, positions: { ...d.positions, [t.id]: x } }));
        }}
        onPlay={() => setActive(true)}
        onPause={() => setActive(false)}
      />
      <header>
        <strong>
          <AudioLines />
          Sidewave
        </strong>
        <span>Guest preview</span>
        {!local() && (
          <a href="/__dev/phase19">
            Project files <ArrowRight size={15} />
          </a>
        )}
      </header>
      <main>
        <section>
          <div className={s.title}>
            {detail && (
              <button aria-label="Back" onClick={() => moveTo(null)}>
                <ArrowLeft />
              </button>
            )}
            <h1>{detail?.title ?? "Listen"}</h1>
          </div>
          {detail ? (
            <>
              <div className={s.detail}>
                {image(detail)}
                <div>
                  <small>
                    {detail.genre} · {detail.author}
                  </small>
                  <button className={s.follow} onClick={() => save(detail.id)}>
                    {saved(detail.id) ? (
                      <Check size={18} />
                    ) : (
                      <CirclePlus size={18} />
                    )}
                    {detail.book
                      ? saved(detail.id)
                        ? "Saved"
                        : "Save book"
                      : saved(detail.id)
                        ? "Following"
                        : "Follow"}
                  </button>
                </div>
              </div>
              <h2>{detail.book ? "Chapters" : "Episodes"}</h2>
              {clips(detail.chapters)}
            </>
          ) : (
            <>
              <nav>
                {tabs.map((n, i) => (
                  <button
                    key={n}
                    aria-pressed={tab === i}
                    onClick={() => select(i)}
                  >
                    {n}
                  </button>
                ))}
              </nav>
              {tab === 0 && (
                <>
                  <h2>Audiobooks</h2>
                  <div className={s.books}>
                    {series
                      .filter((x) => x.book)
                      .map((item) => (
                        <button key={item.id} onClick={() => moveTo(item)}>
                          {image(item)}
                          <b>{item.title}</b>
                          <small>{item.author}</small>
                        </button>
                      ))}
                  </div>
                  <h2>Discover podcasts</h2>
                  {shows(series.filter((x) => !x.book))}
                </>
              )}
              {tab === 1 && (
                <>
                  <h2>Following</h2>
                  {following.length ? (
                    shows(following)
                  ) : (
                    <p>Follow a show in Explore to see its episodes here.</p>
                  )}
                  {clips(following.flatMap((x) => x.chapters))}
                </>
              )}
              {tab === 2 && (
                <>
                  <h2>Saved titles</h2>
                  {!owns.length && !library.length && (
                    <p>Save a book or a recording to return to it here.</p>
                  )}
                  {shows(owns)}
                  {clips(library)}
                </>
              )}
              {tab === 3 && (
                <>
                  <h2>Bookmarks</h2>
                  {data.marks.length ? (
                    bookmarks(data.marks)
                  ) : (
                    <p>
                      Use the bookmark button in the player to save a moment.
                    </p>
                  )}
                </>
              )}
            </>
          )}
        </section>
        <div className={s.player} ref={ref}>
          <div className={s.top}>
            <Headphones size={17} />
            {b.book
              ? "CHAPTER " + t.index + " OF " + b.chapters.length
              : "PODCAST SAMPLE"}
          </div>
          <button className={s.art} onClick={() => moveTo(b)}>
            {image(b)}
          </button>
          <h2>{t.title}</h2>
          <button className={s.series} onClick={() => moveTo(b)}>
            {b.title} <ChevronRight size={16} />
          </button>
          {error && <p role="alert">{error}</p>}
          <input
            aria-label="Playback position"
            type="range"
            step=".05"
            max={length}
            min="0"
            value={time}
            onChange={(e) => position(+e.target.value)}
          />
          <div className={s.times}>
            <span>{clock(time)}</span>
            <span>{clock(length)}</span>
          </div>
          <div className={s.controls}>
            <button
              aria-label="Back 15 seconds"
              onClick={() => position(time - 15)}
            >
              <RotateCcw />
              15
            </button>
            <button
              className={s.play}
              disabled={!media[t.id]}
              aria-label={active ? "Pause" : "Play"}
              onClick={() => play(t)}
            >
              {active ? (
                <Pause fill="currentColor" />
              ) : (
                <Play fill="currentColor" />
              )}
            </button>
            <button
              aria-label="Forward 15 seconds"
              onClick={() => position(time + 15)}
            >
              15
              <RotateCw />
            </button>
          </div>
          <div className={s.tools}>
            <select
              aria-label="Playback speed"
              value={data.rate}
              onChange={(e) => rate(+e.target.value)}
            >
              {[0.75, 1, 1.25, 1.5, 1.75, 2].map((i) => (
                <option key={i} value={i}>
                  {i}×
                </option>
              ))}
            </select>
            <button
              aria-label="Bookmark moment"
              aria-pressed={marked}
              onClick={bookmark}
            >
              {marked ? <Check /> : <BookmarkPlus />}
            </button>
            <label>
              <Moon size={18} />
              <select
                aria-label="Sleep timer"
                value={timer}
                onChange={(e) => plan(+e.target.value)}
              >
                {[0, -1, 5, 15, 30, 60].map((i) => (
                  <option key={i} value={i}>
                    {i === 0 ? "Off" : i === -1 ? "End" : i + "m"}
                  </option>
                ))}
              </select>
            </label>
            <button
              aria-label="Transcript"
              aria-pressed={transcript}
              onClick={() => expand(!transcript)}
            >
              <BookOpen />
            </button>
          </div>
          {transcript && <p>{t.script}</p>}
          <small>Short sample · Synthetic narration</small>
        </div>
      </main>
      <footer>
        <button
          onClick={() => ref.current?.scrollIntoView({ behavior: "smooth" })}
        >
          {image(b)}
          <span>
            <b>{t.title}</b>
            <small>
              {b.title} · {clock(time)}
            </small>
          </span>
        </button>
        <button
          aria-label={active ? "Pause sample" : "Play sample"}
          onClick={() => play(t)}
        >
          {active ? <Pause /> : <Play />}
        </button>
      </footer>
    </div>
  );
}
