import { useEffect, useRef, useState, type CSSProperties } from "react";
import {
  AudioLines,
  BadgeCheck,
  Bell,
  BellRing,
  ChevronDown,
  ChevronRight,
  Check,
  Play,
  Pause,
  Heart,
  ArrowLeft,
  SkipForward,
  Disc3,
  Shirt,
  X,
  CalendarDays,
  Bookmark,
  RefreshCw,
} from "lucide-react";
import {
  artists,
  local,
  getSamples,
  type Artist,
} from "../endpoints/__dev/artist_GET.schema";
import c from "./__dev.artist.module.css";

const tabs = ["Music", "Playlists", "Events", "Merch", "Stats"];
const tracks = artists.flatMap((a) => a.tracks.map((t) => ({ ...t, a })));
type Song = (typeof tracks)[number];
const lookup = (id: string) => tracks.find((t) => t.id === id)!;
const records = artists
  .flatMap((a) => [
    {
      id: a.album,
      a,
      title: a.title,
      kind: "Album",
      date: a.date,
      ids: a.tracks.slice(0, 2).map((t) => t.id),
    },
    {
      id: a.single,
      a,
      title: lookup(a.single).title,
      kind: "Single",
      date: a.earlier,
      ids: [a.single],
    },
  ])
  .sort((a, b) => b.date.localeCompare(a.date));
const key = "sidewave.artists.guest.1";
type Choices = Record<string, string>;
function read(): Choices {
  try {
    return JSON.parse(localStorage.getItem(key) || "{}") || {};
  } catch {
    return {};
  }
}
const sizeOptions = ["XS", "S", "M", "L", "XL", "2XL"];
const day = 86400000;
export default function Artists() {
  const [index, setIndex] = useState(0),
    a = artists[index];
  const [view, setView] = useState("Music"),
    [filter, setFilter] = useState("All"),
    [size, setSize] = useState(""),
    [choices, setChoices] = useState<Choices>(read);
  const [paths, setPaths] = useState<Choices>({}),
    [failed, fail] = useState(false),
    [retry, reload] = useState(0);
  const [queue, setQueue] = useState<string[]>([]),
    [playing, play] = useState(false),
    [error, setError] = useState(false),
    [progress, setProgress] = useState(0);
  const audio = useRef<HTMLAudioElement>(null);
  const current = queue.length ? lookup(queue[0]) : null;
  useEffect(() => {
    let active = true,
      urls: string[] = [];
    getSamples()
      .then((map) => {
        if (!active) {
          Object.values(map).forEach((url) => URL.revokeObjectURL(url));
          return;
        }
        urls = Object.values(map);
        setPaths(map);
      })
      .catch(() => {
        if (active) fail(true);
      });
    return () => {
      active = false;
      urls.forEach((url) => URL.revokeObjectURL(url));
    };
  }, [retry]);
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(choices));
    } catch {}
  }, [choices]);
  const set = (k: string, value: string) =>
    setChoices((prev) => ({ ...prev, [k]: value }));
  const toggle = (k: string) => set(k, choices[k] ? "" : "1");
  const followKey = "follow:" + a.id,
    bell = "bell:" + a.id,
    shirt = "tee:" + a.id,
    vinyl = "vinyl:" + a.id;
  const follow = !!choices[followKey],
    alerts = !!choices[bell];
  const incoming = records.filter((r) => choices["bell:" + r.a.id]);
  const unread = incoming.filter((r) => !choices["read:" + r.id]);
  const savedMerch = artists
    .flatMap((b) =>
      ["tee", "vinyl"].map((kind) => ({ b, kind, k: kind + ":" + b.id })),
    )
    .filter(({ k }) => choices[k]);
  const releases = records.filter((r) => r.a === a);
  const personal = (id: string): number[] =>
    JSON.parse(choices["plays:" + id] || "[]").filter(
      (t: number) => Date.now() - t < 28 * day,
    );
  const count = (id: string) => personal(id).length;
  const ranked = [a.single, ...a.tracks.slice(0, 2).map((t) => t.id)].sort(
    (x, y) => count(y) - count(x),
  );
  const archive = ranked.flatMap((id) => personal(id)),
    total = archive.length;
  const weeks = [3, 2, 1, 0].map(
    (w) =>
      archive.filter((t) => Math.floor((Date.now() - t) / (day * 7)) === w)
        .length,
  );
  const target = records.find((r) => r.id === view);
  const navigate = (v: string, b: Artist = a) => {
    setIndex(artists.indexOf(b));
    setFilter("All");
    setView(v);
    setSize("");
    window.scrollTo(0, 0);
  };
  const remember = (id: string) =>
    setChoices((p) => ({
      ...p,
      ["plays:" + id]: JSON.stringify(
        [Date.now(), ...JSON.parse(p["plays:" + id] || "[]")].slice(0, 200),
      ),
    }));
  const run = async (list: string[], restart = false) => {
    const el = audio.current;
    if (!el) return;
    setError(false);
    if (!list.length) {
      el.pause();
      setQueue([]);
      setProgress(0);
      return;
    }
    const id = list[0],
      fresh = restart || current?.id !== id;
    if (!fresh && !el.paused) {
      el.pause();
      return;
    }
    if (fresh) {
      el.src = paths[id];
      setQueue(list);
      setProgress(0);
    }
    try {
      await el.play();
      if (fresh) remember(id);
    } catch (e) {
      if ((e as Error).name !== "AbortError") setError(true);
    }
  };
  const active = playing && current?.a === a;
  const art = (t: Song, large = false) => (
    <span className={large ? c.sleeve : c.thumb}>
      <img src={paths[t.id === t.a.single ? t.a.album : t.a.id]} alt="" />
      {t.id !== t.a.single && <span>{t.a.title}</span>}
    </span>
  );
  const songList = (list: string[]) =>
    list.map((id, i) => {
      const t = lookup(id),
        now = current?.id === id;
      return (
        <div key={id} className={c.track}>
          <button
            aria-label={(playing && now ? "Pause " : "Play ") + t.title}
            className={c.row}
            onClick={() => void run(list.slice(i))}
          >
            <small>{now && playing ? <AudioLines size={16} /> : i + 1}</small>
            {art(t)}
            <span>
              <strong className={now ? c.bright : ""}>{t.title}</strong>
              <em>{view === "Stats" ? count(id) + " plays" : t.a.artist}</em>
            </span>
          </button>
          <button
            className={c.icon}
            aria-label={"Save " + t.title}
            aria-pressed={!!choices["song:" + id]}
            onClick={() => toggle("song:" + id)}
          >
            <Heart
              size={19}
              fill={choices["song:" + id] ? "currentColor" : "none"}
            />
          </button>
        </div>
      );
    });
  const releaseRow = (r: (typeof records)[number], inbox = false) => (
    <button
      className={c.row}
      key={r.id}
      onClick={() => {
        set("read:" + r.id, "1");
        navigate(r.id, r.a);
      }}
    >
      {art(lookup(r.ids[0]))}
      <span>
        <strong>{r.title}</strong>
        <em>
          {inbox ? r.a.artist + " · " : ""}
          {r.kind} · {r.date.slice(0, 4)}
        </em>
      </span>
      {inbox && !choices["read:" + r.id] ? <i /> : <ChevronRight size={19} />}
    </button>
  );
  const artistRow = (b: Artist) => (
    <button className={c.row} key={b.id} onClick={() => navigate("Music", b)}>
      <img className={c.portrait} src={paths[b.id]} alt="" />
      <span>
        <strong>
          {b.artist}
          {b.verified && <BadgeCheck size={15} color="#83cafa" />}
        </strong>
        <em>{b.genre}</em>
      </span>
      <ChevronRight size={17} />
    </button>
  );
  const followArtist = () =>
    setChoices((p) => ({
      ...p,
      [followKey]: follow ? "" : "1",
      [bell]: follow ? "" : p[bell] || "",
    }));
  const subscribe = () =>
    setChoices((p) => ({ ...p, [followKey]: "1", [bell]: alerts ? "" : "1" }));
  const buttons = (list: string[], name: string) => (
    <button className={c.primary} onClick={() => void run(list)}>
      {playing && current?.id === list[0] ? (
        <>
          <Pause size={17} />
          Pause
        </>
      ) : (
        <>
          <Play size={17} fill="currentColor" />
          {name}
        </>
      )}
    </button>
  );
  const mini = current && (
    <div className={c.mini}>
      {art(current)}
      <button onClick={() => navigate("Music", current.a)}>
        <strong>{current.title}</strong>
        <em>{error ? "Tap play to retry" : current.a.artist}</em>
      </button>
      <button
        className={c.icon}
        aria-label={playing ? "Pause" : "Play"}
        onClick={() => void run(queue)}
      >
        {playing ? <Pause fill="currentColor" /> : <Play fill="currentColor" />}
      </button>
      <button
        className={c.icon}
        aria-label="Next track"
        disabled={queue.length < 2}
        onClick={() => void run(queue.slice(1), true)}
      >
        <SkipForward size={19} />
      </button>
      <button
        className={c.icon}
        aria-label="Close player"
        onClick={() => void run([])}
      >
        <X size={18} />
      </button>
      <div style={{ width: progress + "%" }} />
    </div>
  );
  const accent = { "--tint": a.color } as CSSProperties;
  const chosen = size || choices[shirt];
  if (!paths[a.id])
    return (
      <main className={c.loading}>
        {failed ? (
          <button
            onClick={() => {
              fail(false);
              reload(retry + 1);
            }}
          >
            <RefreshCw /> Retry loading artist samples
          </button>
        ) : (
          <>
            <AudioLines /> Loading artist samples…
          </>
        )}
      </main>
    );
  return (
    <main className={c.app} style={accent}>
      <title>{a.artist} · Sidewave</title>
      <audio
        ref={audio}
        onPlay={() => play(true)}
        onPause={() => play(false)}
        onEnded={() => void run(queue.slice(1), true)}
        onTimeUpdate={(e) => {
          const el = e.currentTarget;
          setProgress(el.duration ? (el.currentTime / el.duration) * 100 : 0);
        }}
      />
      <div className={c.layout}>
        <article>
          <div className={c.hero}>
            <img src={paths[a.id]} alt={a.artist} />
            <header>
              <button onClick={() => navigate("Artists")}>
                <AudioLines size={21} /> Artists <ChevronDown size={15} />
              </button>
              <button
                aria-label="Release inbox"
                onClick={() => navigate("Inbox")}
              >
                <Bell size={19} />
                {unread.length > 0 && <b>{unread.length}</b>}
              </button>
            </header>
            <div>
              {a.verified && (
                <small>
                  <BadgeCheck size={18} fill="#71c3fc" color="#283862" />{" "}
                  Verified artist
                </small>
              )}
              <h1>{a.artist}</h1>
              <p>{a.genre}</p>
            </div>
          </div>
          <div className={c.content}>
            <div className={c.controls}>
              <button
                className={c.outline}
                aria-pressed={follow}
                onClick={followArtist}
              >
                {follow ? "Following" : "Follow artist"}
              </button>
              <button
                className={c.icon}
                aria-label="Release alerts"
                aria-pressed={alerts}
                onClick={() => navigate("Release alerts")}
              >
                {alerts ? <BellRing size={21} /> : <Bell size={21} />}
              </button>
              <button
                className={c.play}
                aria-label={active ? "Pause artist" : "Play artist"}
                onClick={() => void run(current?.a === a ? queue : ranked)}
              >
                {active ? (
                  <Pause size={25} fill="currentColor" />
                ) : (
                  <Play size={25} fill="currentColor" />
                )}
              </button>
            </div>
            <nav>
              {tabs.map((v) => (
                <button
                  key={v}
                  aria-pressed={view === v}
                  onClick={() => navigate(v)}
                >
                  {v}
                </button>
              ))}
            </nav>
            {!tabs.includes(view) && (
              <button className={c.back} onClick={() => navigate("Music")}>
                <ArrowLeft size={17} /> Artist profile
              </button>
            )}
            {view === "Music" && (
              <>
                <h2>{total ? "Your most played" : "Artist picks"}</h2>
                {songList(ranked)}
                <button
                  className={c.between}
                  onClick={() => navigate("Discography")}
                >
                  <h2>Releases</h2>
                  <ChevronRight />
                </button>
                {releases.map((r) => releaseRow(r))}
                <h2>About {a.artist}</h2>
                <p>{a.bio}</p>
                <button
                  className={c.outline}
                  onClick={() => navigate("Release alerts")}
                >
                  Release alerts
                </button>
                <h2>More artists</h2>
                {artists
                  .filter((b) => b !== a)
                  .slice(0, 3)
                  .map(artistRow)}
              </>
            )}
            {view === "Artists" && (
              <>
                <h2>Browse artists</h2>
                {artists.map(artistRow)}
                <h2>Liked songs</h2>
                {tracks.some((t) => choices["song:" + t.id]) ? (
                  songList(
                    tracks
                      .filter((t) => choices["song:" + t.id])
                      .map((t) => t.id),
                  )
                ) : (
                  <p>Tap a heart to save a track.</p>
                )}
              </>
            )}
            {view === "Discography" && (
              <>
                <h2>Discography</h2>
                <nav>
                  {["All", "Album", "Single"].map((k) => (
                    <button
                      key={k}
                      aria-pressed={filter === k}
                      onClick={() => setFilter(k)}
                    >
                      {k === "All" ? k : k + "s"}
                    </button>
                  ))}
                </nav>
                {releases
                  .filter((r) => filter === "All" || filter === r.kind)
                  .map((r) => releaseRow(r))}
              </>
            )}
            {target && (
              <>
                <div className={c.center}>
                  {art(lookup(target.ids[0]), true)}
                  <h2>{target.title}</h2>
                  <p>
                    {target.kind} · {target.date}
                  </p>
                  {buttons(target.ids, "Play " + target.kind.toLowerCase())}
                </div>
                {songList(target.ids)}
              </>
            )}
            {view === "Playlists" && (
              <>
                <div className={c.center}>
                  <div className={c.grid}>
                    {a.picks.slice(0, 4).map((id) => (
                      <span key={id}>{art(lookup(id))}</span>
                    ))}
                  </div>
                  <h2>{a.list}</h2>
                  <p>
                    Selected by {a.artist} · {a.picks.length} songs
                  </p>
                  {buttons(a.picks, "Play playlist")}{" "}
                  <button
                    className={c.outline}
                    onClick={() => toggle("list:" + a.id)}
                  >
                    {choices["list:" + a.id] ? "Saved" : "Save playlist"}
                  </button>
                </div>
                {songList(a.picks)}
                {artists.some((b) => choices["list:" + b.id]) && (
                  <>
                    <h2>Saved playlists</h2>
                    {artists
                      .filter((b) => choices["list:" + b.id])
                      .map((b) => (
                        <button
                          key={b.id}
                          className={c.row}
                          onClick={() => navigate("Playlists", b)}
                        >
                          <Bookmark />
                          <span>
                            {b.list}
                            <em>{b.artist}</em>
                          </span>
                          <ChevronRight />
                        </button>
                      ))}
                  </>
                )}
              </>
            )}
            {view === "Events" && (
              <>
                <h2>See {a.artist} live</h2>
                {a.shows.map((e) => (
                  <button
                    className={c.row}
                    key={e.id}
                    onClick={() => toggle("show:" + e.id)}
                  >
                    <time>
                      {e.month}
                      <strong>{e.day}</strong>
                    </time>
                    <span>
                      {e.place}
                      <em>{e.city} · 2027</em>
                    </span>
                    {choices["show:" + e.id] ? <Check /> : <CalendarDays />}
                    {choices["show:" + e.id] ? "Saved" : "Save"}
                  </button>
                ))}
                <p>Sample tour dates. Saved dates stay in this browser.</p>
              </>
            )}
            {view === "Merch" && (
              <>
                <h2>Tour collection</h2>
                <div className={c.products}>
                  <button onClick={() => navigate("Tour tee")}>
                    <div className={c.tee}>
                      <Shirt fill="#1a191d" />
                      <img src={paths[a.id]} alt="" />
                    </div>
                    Tour tee <em>$32 {choices[shirt] && "· Saved"}</em>
                  </button>
                  <button onClick={() => navigate("Color vinyl")}>
                    <div className={c.vinyl}>
                      <Disc3 />
                      {art(lookup(a.tracks[0].id))}
                    </div>
                    Color vinyl <em>$26 {choices[vinyl] && "· Saved"}</em>
                  </button>
                </div>
                <h2>My wishlist</h2>
                {!savedMerch.length && (
                  <p>Choose a size or save a record from an artist store.</p>
                )}
                {savedMerch.map(({ b, k, kind }) => (
                  <button key={k} className={c.row} onClick={() => set(k, "")}>
                    {kind === "tee" ? <Shirt /> : <Disc3 />}
                    <span>
                      {b.artist}
                      <em>
                        {kind === "tee"
                          ? "Tour tee · " + choices[k]
                          : "Color vinyl"}
                      </em>
                    </span>
                    Remove
                  </button>
                ))}
              </>
            )}
            {["Tour tee", "Color vinyl"].includes(view) && (
              <div className={c.center}>
                <h2>{view}</h2>
                {view === "Tour tee" ? (
                  <>
                    <div className={c.tee}>
                      <Shirt fill="#1a191d" />
                      <img src={paths[a.id]} alt="" />
                    </div>
                    <p>Black cotton crew neck · $32 USD</p>
                    <nav>
                      {sizeOptions.map((s) => (
                        <button
                          key={s}
                          onClick={() => setSize(s)}
                          aria-pressed={chosen === s}
                        >
                          {s}
                        </button>
                      ))}
                    </nav>
                    <button
                      disabled={!chosen}
                      className={c.primary}
                      onClick={() => {
                        set(shirt, chosen === choices[shirt] ? "" : chosen);
                        navigate("Merch");
                      }}
                    >
                      {chosen && chosen === choices[shirt]
                        ? "Remove from wishlist"
                        : "Save to wishlist"}
                    </button>
                  </>
                ) : (
                  <>
                    <div className={c.vinyl}>
                      <Disc3 />
                      {art(lookup(a.tracks[0].id))}
                    </div>
                    <p>{a.title} · $26 USD</p>
                    <button
                      className={c.primary}
                      onClick={() => {
                        toggle(vinyl);
                        navigate("Merch");
                      }}
                    >
                      {choices[vinyl]
                        ? "Remove from wishlist"
                        : "Save to wishlist"}
                    </button>
                  </>
                )}
                <p>Demo merchandise. Purchasing is unavailable.</p>
              </div>
            )}
            {view === "Release alerts" && (
              <>
                <h2>New music from {a.artist}</h2>
                <p>
                  See albums and singles in your release inbox. Turning alerts
                  on also follows this artist.
                </p>
                <button
                  className={c.outline}
                  aria-pressed={alerts}
                  onClick={subscribe}
                >
                  {alerts ? "Turn alerts off" : "Turn alerts on"}
                </button>{" "}
                <button className={c.primary} onClick={() => navigate("Inbox")}>
                  Open inbox
                </button>
              </>
            )}
            {view === "Inbox" && (
              <>
                <h2>{unread.length} unread</h2>
                {!!unread.length && (
                  <button
                    className={c.outline}
                    onClick={() =>
                      setChoices((p) => ({
                        ...p,
                        ...Object.fromEntries(
                          incoming.map((r) => ["read:" + r.id, "1"]),
                        ),
                      }))
                    }
                  >
                    Mark all read
                  </button>
                )}
                {incoming.map((r) => releaseRow(r, true))}
                <h2>Artist alerts</h2>
                {artists.map((b) => (
                  <button
                    className={c.row}
                    key={b.id}
                    onClick={() => navigate("Release alerts", b)}
                  >
                    <img className={c.portrait} src={paths[b.id]} alt="" />
                    <span>{b.artist}</span>
                    {choices["bell:" + b.id] ? <BellRing /> : <Bell />}
                  </button>
                ))}
              </>
            )}
            {view === "Stats" && (
              <>
                <h2>Your last 28 days</h2>
                <h3>
                  {total} {total === 1 ? "play" : "plays"}
                </h3>
                <div className={c.chart}>
                  {weeks.map((n, i) => (
                    <div key={i}>
                      {n}
                      <span
                        style={{ height: 4 + (n / Math.max(...weeks, 1)) * 80 }}
                      />
                      {4 - i}w
                    </div>
                  ))}
                </div>
                <p>Weekly plays in this browser, oldest to newest</p>
                {songList(ranked.filter(count))}
                <h2>Artist audience</h2>
                <p>
                  Guest listening is private. The signed-in Flutter app supports
                  opt-in audience counts.
                </p>
              </>
            )}
            <footer>
              Sidewave · Guest preview
              {!local() && <a href="/__dev/phase20">Project files</a>}
            </footer>
          </div>
          {mini}
        </article>
        <aside>
          <h2>Artists</h2>
          {artists.map(artistRow)}
          <button className={c.outline} onClick={() => navigate("Inbox")}>
            Release inbox {unread.length || ""}
          </button>
        </aside>
      </div>
    </main>
  );
}
