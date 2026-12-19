import { useState, useEffect, useRef, type CSSProperties } from "react";
import {
  AudioLines,
  ArrowLeft,
  ArrowUp,
  ChevronRight,
  Heart,
  Play,
  Pause,
  Search,
  Mail,
  Pencil,
  Check,
  Plus,
  Users,
  Bookmark,
  Share2,
  SkipForward,
  X,
  Headphones,
  UserRoundPlus,
  CheckCircle2,
} from "lucide-react";
import {
  artists,
  getSamples,
} from "../../phase20/endpoints/__dev/artist_GET.schema";
import c from "./__dev.socialmix.module.css";

const tracks = artists.flatMap((a) => a.tracks.map((t) => ({ ...t, a })));
const song = (id: string) => tracks.find((t) => t.id === id)!;
const local = () =>
  location.protocol === "file:" ||
  location.pathname.endsWith("/floot/socialmix.html");
const key = "sidewave.mix.guest.1";
type Mix = { title: string; ids: string[] };
const people = [
  {
    name: "Alex Park",
    handle: "alexpark",
    bio: "Dream pop, R&B and rain on the window.",
    color: "#c8b3ed",
    title: "City lights",
    ids: ["neon-rain", "glass-hours", "violet-skies", "night-service"],
    likes: 5,
  },
  {
    name: "Uma Rivera",
    handle: "umawaves",
    bio: "Tiny venues and long train rides.",
    color: "#f7b6d1",
    title: "Window seat",
    ids: ["glass-hours", "neon-rain", "blue-hour", "open-window"],
    likes: 11,
  },
  {
    name: "Noah Bell",
    handle: "noahbell",
    bio: "Live recordings and new discoveries.",
    color: "#b9e0d3",
    title: "Night bus",
    ids: ["night-service", "the-long-way", "slow-motion", "soft-tides"],
    likes: 8,
  },
  {
    name: "Mina Lee",
    handle: "leemina",
    bio: "Usually listening on my bike.",
    color: "#f0d199",
    title: "Soft focus",
    ids: ["soft-tides", "after-the-bridge", "blue-hour", "open-window"],
    likes: 19,
  },
  {
    name: "Kai Lin",
    handle: "kailin",
    bio: "A little bit of jazz with my coffee.",
    color: "#a9d7ff",
    title: "By the water",
    ids: ["violet-skies", "second-set", "april-sun", "the-long-way"],
    likes: 4,
  },
];
const initial = {
  mine: { title: people[0].title, ids: people[0].ids },
  liked: [1],
  following: [1, 3],
  received: "pending",
  saved: [] as Mix[],
  sent: [] as { peer: number; role: string; title: string }[],
  shared: [] as Mix[],
  sharing: false,
};
function restore(): typeof initial {
  try {
    return { ...initial, ...JSON.parse(localStorage.getItem(key) || "{}") };
  } catch {
    return initial;
  }
}
const screens = {
  feed: "Listener mixes",
  mix: "Listener mix",
  edit: "Feature a mix",
  picker: "Choose songs",
  confirm: "Publish mix",
  inbox: "Playlist invites",
  friends: "Invite friends",
  role: "Choose a role",
  activity: "Friend activity",
  library: "Your playlists",
  share: "Share mix",
  profile: "Listener profile",
};
type Screen = keyof typeof screens;
const roster = [1, 2, 3, 4];
const count = (n: number) => n + (n === 1 ? " song" : " songs");
export default function Social() {
  const [state, setState] = useState(restore);
  const [view, select] = useState<Screen>("feed"),
    [who, focus] = useState(1),
    [filter, setFilter] = useState("Discover"),
    [query, search] = useState("");
  const [draft, edit] = useState<Mix>(state.mine),
    [sent, outbox] = useState(false),
    [peer, invite] = useState(1),
    [sharing, setSharing] = useState<Mix>(people[1]),
    [notice, tell] = useState("");
  const [urls, setUrls] = useState<Record<string, string>>({}),
    [failed, fail] = useState(false),
    [queue, setQueue] = useState<string[]>([]),
    [playing, play] = useState(false),
    [progress, seek] = useState(0);
  const player = useRef<HTMLAudioElement>(null);
  const current = queue.length ? song(queue[0]) : null;
  const person = people[who],
    mix = who === 0 ? state.mine : person;
  const move = (v: Screen) => {
    select(v);
    tell("");
    search("");
    window.scrollTo(0, 0);
  };
  const open = (n: number) => {
    focus(n);
    move("mix");
  };
  const update = (delta: Partial<typeof initial>) =>
    setState((s) => ({ ...s, ...delta }));
  const toggle = (k: "liked" | "following", n: number) =>
    update({
      [k]: state[k].includes(n)
        ? state[k].filter((i) => i !== n)
        : [...state[k], n],
    });
  const updateDraft = (song: string) =>
    edit({
      ...draft,
      ids: draft.ids.includes(song)
        ? draft.ids.filter((k) => k !== song)
        : draft.ids.length < 12
          ? [...draft.ids, song]
          : draft.ids,
    });
  const beginEdit = () => {
    edit({ ...state.mine, ids: [...state.mine.ids] });
    move("edit");
  };
  const showInvites = () => {
    outbox(false);
    move("inbox");
  };
  const friends = roster.filter(
    (n) => state.following.includes(n) && [1, 3, 4].includes(n),
  );
  const common = (n: number) =>
    people[n].ids.filter((i) => state.mine.ids.includes(i)).length;
  const cards = roster
    .filter(
      (n) =>
        (filter === "Discover" ||
          (filter === "Liked" ? state.liked : state.following).includes(n)) &&
        [people[n].title, people[n].name, "@" + people[n].handle]
          .join(" ")
          .toLowerCase()
          .includes(query.toLowerCase().trim()),
    )
    .sort((x, y) => common(y) - common(x));
  const liked = (n: number) =>
    people[n].likes + Number(state.liked.includes(n));
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(state));
    } catch {}
  }, [state]);
  useEffect(() => {
    const n = new URL(location.href).searchParams.get("listener");
    if (n && roster.includes(Number(n))) open(Number(n));
    if (local()) {
      const map: Record<string, string> = {};
      for (const a of artists) {
        map[a.id] = "../assets/art/cover" + a.photo + ".jpg";
        map[a.album] = "../assets/art/cover" + a.cover + ".jpg";
        for (const t of a.tracks)
          map[t.id] = "../assets/previews/" + t.id + ".mp3";
      }
      setUrls(map);
      return;
    }
    let ready = true;
    let list: string[] = [];
    getSamples()
      .then((paths) => {
        list = Object.values(paths);
        if (ready) setUrls(paths);
        else list.forEach((u) => URL.revokeObjectURL(u));
      })
      .catch(() => {
        if (ready) fail(true);
      });
    return () => {
      ready = false;
      list.forEach((u) => URL.revokeObjectURL(u));
    };
  }, []);
  const run = async (ids: string[], force = false) => {
    const el = player.current;
    if (!el) return;
    if (!ids.length) {
      el.pause();
      setQueue([]);
      seek(0);
      return;
    }
    if (!force && ids[0] === current?.id && !el.paused) {
      el.pause();
      return;
    }
    if (force || ids[0] !== current?.id) {
      el.src = urls[ids[0]];
      seek(0);
      setQueue(ids);
    }
    try {
      await el.play();
    } catch (e) {
      if ((e as Error).name !== "AbortError")
        tell("Couldn’t play the sample. Try again.");
    }
  };
  function cover(id: string) {
    const t = song(id);
    return (
      <span key={id} className={c.art}>
        <img alt="" src={urls[id === t.a.single ? t.a.album : t.a.id]} />
        {id !== t.a.single && <small>{t.a.title}</small>}
      </span>
    );
  }
  function grid(ids: string[], dim = 86) {
    return (
      <span style={{ width: dim }} className={c.grid}>
        {ids.length < 1 ? (
          <AudioLines size={42} />
        ) : ids.length < 4 ? (
          cover(ids[0])
        ) : (
          ids.slice(0, 4).map(cover)
        )}
      </span>
    );
  }
  function face(i: number) {
    const p = people[i];
    return (
      <span className={c.face} style={{ background: p.color }}>
        {p.name
          .split(" ")
          .map((n) => n[0])
          .join("")}
      </span>
    );
  }
  const card = (n: number) => {
    const p = people[n];
    return (
      <button
        className={c.card}
        key={n}
        onClick={() => open(n)}
        style={{ "--shade": p.color } as CSSProperties}
      >
        <span>
          {grid(p.ids)}
          <span>
            <strong>{p.title}</strong>
            <em>@{p.handle}</em>
            <b>
              {common(n)
                ? count(common(n)) + " in common"
                : count(p.ids.length)}
            </b>
          </span>
        </span>
        <span>
          {face(n)}
          <span>{p.name}</span>
          <Heart
            size={17}
            fill={state.liked.includes(n) ? "currentColor" : "none"}
          />
          {liked(n)} <ChevronRight size={18} />
        </span>
      </button>
    );
  };
  const input = (placeholder: string) => (
    <label className={c.input}>
      <Search size={20} />
      <input
        type="search"
        value={query}
        placeholder={placeholder}
        aria-label={placeholder}
        onChange={(e) => search(e.target.value)}
      />
    </label>
  );
  const tabs = (
    items: string[],
    active: string,
    click: (v: string) => void,
  ) => (
    <nav>
      {items.map((v) => (
        <button key={v} aria-pressed={active === v} onClick={() => click(v)}>
          {v}
        </button>
      ))}
    </nav>
  );
  const songRows = (ids: string[]) =>
    ids.map((id, n) => {
      const t = song(id);
      return (
        <button
          key={id}
          className={c.row}
          onClick={() => void run(ids.slice(n))}
        >
          {cover(t.id)}
          <span>
            <strong className={id === current?.id ? c.on : ""}>
              {t.title}
            </strong>
            <em>
              {t.a.artist}
              {who !== 0 && state.mine.ids.includes(id) ? " · In common" : ""}
            </em>
          </span>
          {playing && id === current?.id ? (
            <Pause size={17} />
          ) : (
            <Play size={17} />
          )}
        </button>
      );
    });
  const collaborate = (m: Mix) => {
    setSharing(m);
    if (!state.shared.some((s) => s.title === m.title))
      update({ shared: [m, ...state.shared] });
    move("friends");
  };
  const copy = async () => {
    const text =
      mix.title +
      " by @" +
      person.handle +
      "\n" +
      mix.ids.map((i) => song(i).title + " · " + song(i).a.artist).join("\n");
    try {
      await navigator.clipboard.writeText(text);
      tell("Mix details copied");
    } catch {
      tell("Select the song list above to copy it.");
    }
  };
  const back = () =>
    move(
      view === "picker" || view === "confirm"
        ? "edit"
        : view === "share" || view === "profile"
          ? "mix"
          : view === "role"
            ? "friends"
            : "feed",
    );
  if (!urls[people[0].ids[0]])
    return (
      <main className={c.wait}>
        <AudioLines />
        {failed ? (
          <button onClick={() => location.reload()}>
            Retry loading the samples
          </button>
        ) : (
          "Loading listener mixes…"
        )}
      </main>
    );
  return (
    <main className={c.app}>
      <title>Listener mixes · Sidewave</title>
      <audio
        ref={player}
        onPlay={() => play(true)}
        onPause={() => play(false)}
        onTimeUpdate={(e) =>
          seek(
            e.currentTarget.duration
              ? (100 * e.currentTarget.currentTime) / e.currentTarget.duration
              : 0,
          )
        }
        onEnded={() => void run(queue.slice(1), true)}
      />
      <div className={c.layout}>
        <article
          style={
            {
              "--tone":
                view === "mix" || view === "profile"
                  ? "#553244"
                  : ["friends", "role", "inbox", "activity"].includes(view)
                    ? "#164842"
                    : "#48365c",
            } as CSSProperties
          }
        >
          <header>
            {view === "feed" ? (
              <AudioLines color="#d9bdfd" size={26} />
            ) : (
              <button aria-label="Back" onClick={back}>
                <ArrowLeft />
              </button>
            )}
            <h1>{screens[view]}</h1>
            <button aria-label="Playlist invites" onClick={showInvites}>
              <Mail size={23} />
              {state.received === "pending" && <i />}
            </button>
          </header>
          <section>
            {view === "feed" && (
              <>
                {tabs(["Discover", "Following", "Liked"], filter, (v) => {
                  setFilter(v);
                  search("");
                })}
                {input("Search listeners or mixes")}
                {!query && (
                  <>
                    <div className={c.my}>
                      <button
                        className={c.row}
                        onClick={() =>
                          state.mine.ids.length ? open(0) : beginEdit()
                        }
                      >
                        {grid(state.mine.ids, 48)}
                        <span>
                          <strong>{state.mine.title || "Feature a mix"}</strong>
                          <em>
                            {state.mine.ids.length
                              ? "Your featured mix"
                              : "Choose up to 12 songs"}
                          </em>
                        </span>
                      </button>
                      <button
                        aria-label="Edit featured mix"
                        onClick={beginEdit}
                      >
                        <Pencil size={19} />
                      </button>
                    </div>
                    {state.received === "pending" && (
                      <button className={c.row} onClick={showInvites}>
                        <span className={c.tile}>
                          <Mail size={21} />
                        </span>
                        <span>
                          <strong>Playlist invites</strong>
                          <em>1 waiting</em>
                        </span>
                        <ChevronRight size={20} />
                      </button>
                    )}
                  </>
                )}
                <h2>
                  {filter === "Following"
                    ? "People you follow"
                    : filter === "Liked"
                      ? "Liked mixes"
                      : "Picked by listeners"}
                </h2>
                {filter === "Discover" && state.mine.ids.length > 0 && (
                  <p>Mixes with songs you both picked come first.</p>
                )}
                {cards.map(card)}
                {!cards.length && (
                  <p>
                    {query
                      ? "No results. Try a name or mix title."
                      : "No mixes here yet. Try Discover."}
                  </p>
                )}
                <button className={c.row} onClick={() => move("library")}>
                  <Bookmark />
                  Your playlists
                  <ChevronRight />
                </button>
                <button className={c.row} onClick={() => move("activity")}>
                  <Headphones />
                  Friend activity
                  <ChevronRight />
                </button>
              </>
            )}
            {view === "mix" && (
              <>
                <div className={c.center}>
                  {grid(mix.ids, 178)}
                  <h2>{mix.title}</h2>
                  <p>
                    {count(mix.ids.length)} · {liked(who)} likes
                  </p>
                </div>
                <button className={c.row} onClick={() => move("profile")}>
                  {face(who)}
                  <span>
                    <strong>{person.name}</strong>
                    <em>@{person.handle}</em>
                  </span>
                  <ChevronRight size={20} />
                </button>
                <p>{person.bio}</p>
                <div className={c.controls}>
                  {who === 0 ? (
                    <button aria-label="Edit mix" onClick={beginEdit}>
                      <Pencil />
                    </button>
                  ) : (
                    <button
                      aria-label={
                        state.liked.includes(who) ? "Unlike mix" : "Like mix"
                      }
                      aria-pressed={state.liked.includes(who)}
                      onClick={() => toggle("liked", who)}
                    >
                      <Heart
                        fill={
                          state.liked.includes(who) ? "currentColor" : "none"
                        }
                      />
                    </button>
                  )}
                  <button
                    aria-label="Save a copy"
                    onClick={() => {
                      if (!state.saved.some((m) => m.title === mix.title))
                        update({ saved: [mix, ...state.saved] });
                      move("library");
                    }}
                  >
                    <Bookmark />
                  </button>
                  <button
                    className={c.play}
                    aria-label={
                      playing && current && mix.ids.includes(current.id)
                        ? "Pause mix"
                        : "Play mix"
                    }
                    onClick={() =>
                      void run(
                        current && mix.ids.includes(current.id)
                          ? mix.ids.slice(mix.ids.indexOf(current.id))
                          : mix.ids,
                      )
                    }
                  >
                    {playing && current && mix.ids.includes(current.id) ? (
                      <Pause fill="currentColor" />
                    ) : (
                      <Play fill="currentColor" />
                    )}
                  </button>
                  <button aria-label="Share mix" onClick={() => move("share")}>
                    <Share2 />
                  </button>
                  <button
                    aria-label="Start shared copy"
                    onClick={() => collaborate(mix)}
                  >
                    <UserRoundPlus />
                  </button>
                </div>
                {who !== 0 && (
                  <div className={c.center}>
                    <button
                      className={c.outline}
                      onClick={() => toggle("following", who)}
                    >
                      {state.following.includes(who) ? "Unfollow" : "Follow"}
                    </button>
                  </div>
                )}
                {songRows(mix.ids)}
              </>
            )}
            {view === "profile" && (
              <>
                <div className={c.center}>
                  {face(who)}
                  <h2>{person.name}</h2>
                  <p>@{person.handle}</p>
                  <p>{person.bio}</p>
                </div>
                <button className={c.row} onClick={() => open(who)}>
                  {grid(mix.ids, 52)}
                  <span>
                    {mix.title}
                    <em>Featured mix</em>
                  </span>
                  <ChevronRight />
                </button>
                {who === 0 ? (
                  <button className={c.primary} onClick={beginEdit}>
                    Edit mix
                  </button>
                ) : (
                  <button
                    className={c.primary}
                    onClick={() => toggle("following", who)}
                  >
                    {state.following.includes(who) ? "Unfollow" : "Follow"}
                  </button>
                )}
              </>
            )}
            {view === "share" && (
              <>
                <div className={c.center}>
                  {grid(mix.ids, 126)}
                  <h2>{mix.title}</h2>
                  <p>By @{person.handle}</p>
                </div>
                {mix.ids.map((i) => (
                  <p key={i}>
                    {song(i).title} · {song(i).a.artist}
                  </p>
                ))}
                <button className={c.primary} onClick={() => void copy()}>
                  Copy mix details
                </button>
              </>
            )}
            {view === "edit" && (
              <>
                <div className={c.center}>{grid(draft.ids, 130)}</div>
                <label className={c.input}>
                  <input
                    aria-label="Mix name"
                    maxLength={60}
                    value={draft.title}
                    placeholder="Mix name"
                    onChange={(e) => edit({ ...draft, title: e.target.value })}
                  />
                </label>
                <p>
                  Guest changes stay in this browser. Only your chosen songs
                  appear on your profile.
                </p>
                <button className={c.secondary} onClick={() => move("picker")}>
                  Choose songs
                </button>
                <h2>{draft.ids.length} of 12 songs</h2>
                {draft.ids.map((id, i) => (
                  <div key={id} className={c.row}>
                    {cover(id)}
                    <span>
                      {song(id).title}
                      <em>{song(id).a.artist}</em>
                    </span>
                    {i > 0 && (
                      <button
                        aria-label={"Move " + song(id).title + " up"}
                        onClick={() => {
                          const ids = [...draft.ids];
                          ids.splice(i - 1, 0, ...ids.splice(i, 1));
                          edit({ ...draft, ids });
                        }}
                      >
                        <ArrowUp size={20} />
                      </button>
                    )}
                    <button
                      aria-label={"Remove " + song(id).title}
                      onClick={() => updateDraft(id)}
                    >
                      <X size={19} />
                    </button>
                  </div>
                ))}
                <button
                  className={c.primary}
                  disabled={!draft.title.trim() || draft.ids.length === 0}
                  onClick={() => move("confirm")}
                >
                  Save changes
                </button>
                {!!state.mine.ids.length && (
                  <button
                    className={c.secondary}
                    onClick={() => {
                      update({ mine: { title: "", ids: [] } });
                      move("feed");
                    }}
                  >
                    Remove featured mix
                  </button>
                )}
              </>
            )}
            {view === "confirm" && (
              <>
                <div className={c.center}>
                  {grid(draft.ids, 178)}
                  <h2>{draft.title}</h2>
                  <p>
                    This preview saves the featured mix to your browser only.
                  </p>
                </div>
                <button
                  className={c.primary}
                  onClick={() => {
                    update({ mine: { ...draft, title: draft.title.trim() } });
                    move("feed");
                  }}
                >
                  Publish mix
                </button>
                <button className={c.secondary} onClick={() => move("edit")}>
                  Keep editing
                </button>
              </>
            )}
            {view === "picker" && (
              <>
                {input("Find a song or artist")}
                <h2>{draft.ids.length} of 12 selected</h2>
                <button className={c.primary} onClick={() => move("edit")}>
                  Done
                </button>
                {tracks
                  .filter((t) =>
                    (t.title + " " + t.a.artist)
                      .toLowerCase()
                      .includes(query.toLowerCase()),
                  )
                  .map((t) => (
                    <button
                      key={t.id}
                      className={c.row}
                      disabled={
                        draft.ids.length === 12 && !draft.ids.includes(t.id)
                      }
                      onClick={() => updateDraft(t.id)}
                    >
                      {cover(t.id)}
                      <span>
                        {t.title}
                        <em>{t.a.artist}</em>
                      </span>
                      {draft.ids.includes(t.id) ? (
                        <CheckCircle2 color="#d9bdfe" />
                      ) : (
                        <Plus />
                      )}
                    </button>
                  ))}
              </>
            )}
            {view === "library" && (
              <>
                {["Saved copies", "Shared playlists"].map((label, n) => (
                  <div key={label}>
                    <h2>{label}</h2>
                    {!(n ? state.shared : state.saved).length && (
                      <p>Open a mix to make a copy.</p>
                    )}
                    {(n ? state.shared : state.saved).map((m, i) => (
                      <div key={i} className={c.my}>
                        <button
                          className={c.row}
                          onClick={() => void run(m.ids)}
                        >
                          {grid(m.ids, 48)}
                          <span>
                            {m.title}
                            <em>{count(m.ids.length)}</em>
                          </span>
                          <Play size={18} />
                        </button>
                        {!!n && m.title !== "Long way home" && (
                          <button
                            aria-label="Invite friends"
                            onClick={() => collaborate(m)}
                          >
                            <UserRoundPlus />
                          </button>
                        )}
                      </div>
                    ))}
                  </div>
                ))}
              </>
            )}
            {view === "inbox" && (
              <>
                {tabs(["Received", "Sent"], sent ? "Sent" : "Received", (v) =>
                  outbox(v === "Sent"),
                )}
                {!sent && state.received === "pending" && (
                  <div className={c.box}>
                    <h2>Long way home</h2>
                    <div className={c.row}>{face(1)}From Uma Rivera</div>
                    <b>Editor · 19h left</b>
                    <p>Editors can change the title and songs.</p>
                    <button
                      className={c.primary}
                      onClick={() =>
                        update({
                          received: "accepted",
                          shared: [
                            {
                              title: "Long way home",
                              ids: ["the-long-way", "neon-rain", "blue-hour"],
                            },
                            ...state.shared,
                          ],
                        })
                      }
                    >
                      Accept invitation
                    </button>
                    <button
                      className={c.secondary}
                      onClick={() => update({ received: "declined" })}
                    >
                      Decline
                    </button>
                  </div>
                )}
                {sent &&
                  state.sent.map((v, i) => (
                    <div key={i} className={c.box}>
                      <h2>{v.title}</h2>
                      <div className={c.row}>
                        {face(v.peer)}To {people[v.peer].name}
                      </div>
                      <p>{v.role} · Pending</p>
                      <button
                        className={c.secondary}
                        onClick={() =>
                          update({ sent: state.sent.filter((p) => p !== v) })
                        }
                      >
                        Cancel invitation
                      </button>
                    </div>
                  ))}
                {(sent ? !state.sent.length : state.received !== "pending") && (
                  <div className={c.center}>
                    <Mail size={44} />
                    <h2>
                      {!sent && state.received === "accepted"
                        ? "Playlist added"
                        : "No pending invites"}
                    </h2>
                    <p>Accepted invitations appear in Shared playlists.</p>
                  </div>
                )}
                <button className={c.secondary} onClick={() => move("library")}>
                  Shared playlists
                </button>
              </>
            )}
            {view === "friends" && (
              <>
                <h2>{sharing.title}</h2>
                <p>
                  Choose a mutual friend. Invitations are simulated locally. No
                  messages will be sent.
                </p>
                {!friends.length && (
                  <p>Follow Uma Rivera or Mina Lee to try inviting a friend.</p>
                )}
                {friends.map((n) => {
                  const pending = state.sent.some(
                    (x) => x.peer === n && x.title === sharing.title,
                  );
                  return (
                    <button
                      className={c.row}
                      key={n}
                      onClick={() => {
                        if (pending) {
                          outbox(true);
                          move("inbox");
                        } else {
                          invite(n);
                          move("role");
                        }
                      }}
                    >
                      {face(n)}
                      <span>
                        {people[n].name}
                        <em>{pending ? "Pending" : "@" + people[n].handle}</em>
                      </span>
                      {pending ? <Check /> : <UserRoundPlus />}
                    </button>
                  );
                })}
              </>
            )}
            {view === "role" && (
              <>
                <h2>Invite {people[peer].name}</h2>
                <p>{sharing.title} · Preview only</p>
                {["Viewer", "Editor"].map((role) => (
                  <button
                    className={c.row}
                    key={role}
                    onClick={() => {
                      update({
                        sent: [
                          ...state.sent,
                          { peer, role, title: sharing.title },
                        ],
                      });
                      outbox(true);
                      move("inbox");
                    }}
                  >
                    <span>
                      {role}
                      <em>
                        {role === "Editor"
                          ? "Can change tracks and title"
                          : "Can listen"}
                      </em>
                    </span>
                    <ChevronRight />
                  </button>
                ))}
              </>
            )}
            {view === "activity" && (
              <>
                <h2>Last 24 hours</h2>
                <p>
                  Recent songs from mutual friends who enabled activity sharing.
                </p>
                {!!friends.length && (
                  <button
                    className={c.primary}
                    onClick={() =>
                      void run(friends.map((n) => people[n].ids[0]))
                    }
                  >
                    Play friends’ picks
                  </button>
                )}
                {friends.map((n) => (
                  <button
                    key={n}
                    className={c.row}
                    onClick={() => void run([people[n].ids[0]])}
                  >
                    {cover(people[n].ids[0])}
                    <span>
                      {people[n].name}
                      <em>
                        {song(people[n].ids[0]).title} · {12 * n}m ago
                      </em>
                    </span>
                    <Play size={18} />
                  </button>
                ))}
                <button
                  className={c.secondary}
                  aria-pressed={state.sharing}
                  onClick={() => update({ sharing: !state.sharing })}
                >
                  Share listening activity · {state.sharing ? "On" : "Off"}
                </button>
                <p>This preference is simulated in the guest preview.</p>
              </>
            )}
            {notice && <p role="status">{notice}</p>}
            <footer>
              Sidewave · Guest preview
              {!local() && <a href="/__dev/phase21">Flutter screens</a>}
            </footer>
          </section>
          {current && (
            <div className={c.mini}>
              {cover(current.id)}
              <span>
                {current.title}
                <em>{current.a.artist}</em>
              </span>
              <button
                aria-label={playing ? "Pause" : "Play"}
                onClick={() => void run(queue)}
              >
                {playing ? (
                  <Pause fill="currentColor" />
                ) : (
                  <Play fill="currentColor" />
                )}
              </button>
              <button
                aria-label="Next track"
                disabled={queue.length < 2}
                onClick={() => void run(queue.slice(1), true)}
              >
                <SkipForward size={20} />
              </button>
              <button aria-label="Close player" onClick={() => void run([])}>
                <X size={19} />
              </button>
              <div style={{ width: progress + "%" }} />
            </div>
          )}
        </article>
        <aside>
          <h2>
            <AudioLines />
            Sidewave
          </h2>
          <button className={c.row} onClick={() => move("feed")}>
            <Users />
            Listener mixes
          </button>
          <button className={c.row} onClick={() => move("activity")}>
            <Headphones />
            Friend activity
          </button>
          <button className={c.row} onClick={() => move("library")}>
            <Bookmark />
            Your playlists
          </button>
          <button className={c.row} onClick={showInvites}>
            <Mail />
            Playlist invites
          </button>
          <h2>Listeners</h2>
          {roster.map((n) => (
            <button
              className={c.row}
              key={n}
              onClick={() => {
                focus(n);
                move("profile");
              }}
            >
              {face(n)}
              <span>
                {people[n].name}
                <em>@{people[n].handle}</em>
              </span>
              <ChevronRight size={17} />
            </button>
          ))}
        </aside>
      </div>
    </main>
  );
}
