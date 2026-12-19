import { useState, useEffect, useRef } from "react";
import {
  ArrowLeft,
  AudioLines,
  Bell,
  Check,
  CheckCheck,
  ChevronRight,
  FolderHeart,
  Headphones,
  ListMusic,
  MessageCircle,
  Music2,
  Pause,
  Play,
  Plus,
  Send,
  Settings2,
  Users,
  X,
} from "lucide-react";
import { samples, getMedia } from "../endpoints/__dev/player_GET.schema";
import c from "./__dev.messages.module.css";
const names = ["Alex Park", "Uma Rivera", "Noah Bell", "Mina Lee", "Kai Lin"];
const colors = ["#edb6ca", "#f6d795", "#acdecc", "#d8bafa", "#a5c4f8"];
const mixes = [
  { name: "After hours", tracks: [0, 2, 4] },
  { name: "Slow mornings", tracks: [1, 3, 7, 5] },
  { name: "City lights", tracks: [2, 6, 4] },
];
type Media = Awaited<ReturnType<typeof getMedia>>;
type Clip = { kind: "song" | "playlist" | "party"; n: number };
type Msg = {
  id: string;
  from: number;
  to: number;
  text: string;
  clip?: Clip;
  at: number;
  read: boolean;
  alert: boolean;
  seen: boolean;
};
type Store = { items: Msg[]; muted: string[]; saved: string[] };
const key = "sidewave.guest.messages17";
const local =
  location.protocol === "file:" ||
  location.pathname.endsWith("/floot/messages.html");
function read(): Store {
  const raw = localStorage.getItem(key);
  if (raw) return JSON.parse(raw);
  const first = (
    from: number,
    to: number,
    text: string,
    ago: number,
    clip?: Clip,
    read = false,
  ): Msg => ({
    id: crypto.randomUUID(),
    from,
    to,
    text,
    clip,
    at: Date.now() - ago * 60000,
    read,
    alert: true,
    seen: read,
  });
  const data = {
    items: [
      first(4, 0, "Are we still on for tonight?", 115, undefined, true),
      first(3, 0, "This one's on repeat", 54, { kind: "song", n: 7 }),
      first(2, 0, "Join my session", 27, { kind: "party", n: 0 }),
      first(1, 0, "Got anything for the night drive?", 17, undefined, true),
      first(0, 1, "Try this one", 11, { kind: "song", n: 2 }, true),
      first(1, 0, "Made a mix for the ride home", 4, {
        kind: "playlist",
        n: 0,
      }),
    ],
    muted: [],
    saved: [],
  };
  localStorage.setItem(key, JSON.stringify(data));
  return data;
}
function title(clip: Clip) {
  return clip.kind === "party"
    ? "Listening session"
    : clip.kind === "song"
      ? samples[clip.n].title
      : mixes[clip.n].name;
}
function age(at: number) {
  const n = Math.max(0, Math.floor((Date.now() - at) / 60000));
  return n < 1
    ? "Now"
    : n < 60
      ? n + "m"
      : n < 1440
        ? Math.floor(n / 60) + "h"
        : Math.floor(n / 1440) + "d";
}
function Avatar({ id }: { id: number }) {
  return (
    <span
      aria-hidden="true"
      className={c.face}
      style={{ backgroundColor: colors[id] }}
    >
      {names[id]
        .split(" ")
        .map((w) => w[0])
        .join("")}
    </span>
  );
}
export default function Messages() {
  const [data, set] = useState<Store>(read);
  const [me, as] = useState(0),
    [peer, to] = useState(1),
    [show, display] = useState(true);
  const [drawer, open] = useState("");
  const [filter, choose] = useState("All");
  const [unread, only] = useState(false);
  const [draft, type] = useState("");
  const [clip, attach] = useState<Clip>();
  const [media, loaded] = useState<Media>([]);
  const [playing, playingNow] = useState(-1);
  const [selected, select] = useState(0);
  const [error, warn] = useState("");
  const [visible, focus] = useState(!document.hidden);
  const audio = useRef<HTMLAudioElement>(null);
  const history = useRef<HTMLDivElement>(null);
  function update(fn: (s: Store) => void) {
    const next = read();
    fn(next);
    next.items = next.items.slice(-200);
    localStorage.setItem(key, JSON.stringify(next));
    set(next);
  }
  useEffect(() => {
    let active = true,
      blobs: Media = [];
    function revoke(list: Media) {
      list.forEach((m) => {
        URL.revokeObjectURL(m.cover);
        URL.revokeObjectURL(m.audio);
      });
    }
    getMedia()
      .then((m) => {
        if (active) {
          blobs = m;
          loaded(m);
        } else revoke(m);
      })
      .catch(() => warn("Audio unavailable. Reload to try again."));
    const change = (e: StorageEvent) => {
      if (e.key === key) set(read());
    };
    const visibility = () => focus(!document.hidden);
    document.addEventListener("visibilitychange", visibility);
    window.addEventListener("storage", change);
    return () => {
      active = false;
      window.removeEventListener("storage", change);
      document.removeEventListener("visibilitychange", visibility);
      revoke(blobs);
    };
  }, []);
  const incoming = (m: Msg) => m.to === me;
  const thread = (p: number) =>
    data.items.filter(
      (m) => (m.from === me && m.to === p) || (m.to === me && m.from === p),
    );
  const chats = names
    .map((_, id) => ({
      id,
      m: thread(id).at(-1),
      count: thread(id).filter((m) => incoming(m) && !m.read).length,
    }))
    .filter((row) => row.id !== me && row.m && (!unread || row.count))
    .sort((a, b) => b.m!.at - a.m!.at);
  const messages = thread(peer);
  useEffect(() => {
    if (
      show &&
      visible &&
      !drawer &&
      messages.some((m) => incoming(m) && !m.read)
    ) {
      update((s) =>
        s.items.forEach((m) => {
          if (incoming(m) && m.from === peer) {
            m.read = true;
            m.seen = true;
          }
        }),
      );
    }
  }, [data, peer, me, show, drawer, visible]);
  useEffect(() => {
    if (history.current)
      history.current.scrollTop = history.current.scrollHeight;
  }, [peer, show, clip, messages.length]);
  function send() {
    if (!draft.trim() && !clip) return;
    update((s) => {
      const alerts =
        !s.muted.includes(peer + ":all") &&
        !s.muted.includes(
          peer + ":" + (clip?.kind === "party" ? "parties" : "messages"),
        );
      s.items.push({
        id: crypto.randomUUID(),
        text: draft.trim(),
        clip,
        at: Date.now(),
        from: me,
        to: peer,
        read: false,
        alert: alerts,
        seen: false,
      });
    });
    type("");
    attach(undefined);
  }
  function play(n: number) {
    const el = audio.current;
    if (!el || !media[n]) return;
    if (playing === n) {
      el.pause();
      playingNow(-1);
      return;
    }
    el.src = media[n].audio;
    playingNow(n);
    el.play().catch((e) => {
      if (e.name !== "AbortError") {
        warn("Audio unavailable");
        playingNow(-1);
      }
    });
  }
  function card(item: Clip, preview = false) {
    const { kind, n } = item;
    const mix = kind === "playlist" ? mixes[n] : null;
    const i = mix ? mix.tracks[0] : n;
    const content = (
      <>
        {kind === "party" ? (
          <span className={c.headphones}>
            <Headphones size={25} />
          </span>
        ) : (
          <img src={media[i]?.cover} alt="" />
        )}
        <span>
          <strong>{title(item)}</strong>
          <small>
            {mix
              ? "Playlist · " + mix.tracks.length + " songs"
              : kind === "party"
                ? "View invitation"
                : samples[n].artist}
          </small>
        </span>
        {preview ? (
          <X size={18} />
        ) : kind === "song" ? (
          playing === n ? (
            <Pause size={21} fill="currentColor" />
          ) : (
            <Play size={21} fill="currentColor" />
          )
        ) : (
          <ChevronRight size={19} />
        )}
      </>
    );
    return (
      <button
        className={c.card}
        aria-label={
          preview
            ? "Remove attachment"
            : kind === "song"
              ? (playing === n ? "Pause " : "Play ") + title(item)
              : "Open " + title(item)
        }
        onClick={() => {
          if (preview) attach(undefined);
          else if (kind === "song") play(n);
          else {
            select(n);
            open(mix ? "Shared playlist" : "Listening invitation");
          }
        }}
      >
        {content}
      </button>
    );
  }
  function choosePeer(n: number) {
    to(n);
    display(true);
    type("");
    attach(undefined);
    open("");
    only(false);
  }
  const alerts = data.items.filter((m) => incoming(m) && m.alert).reverse();
  const filtered = alerts.filter(
    (m) =>
      filter === "All" ||
      (filter === "Unread" && !m.seen) ||
      (filter === "Invites" && m.clip?.kind === "party"),
  );
  const count = alerts.filter((m) => !m.seen).length;
  const mix = mixes[selected];
  const saved = data.saved.includes(me + ":" + selected);
  const src = local ? "party.html" : "/__dev/party";
  const muted = (id: string) => data.muted.includes(me + ":" + id);
  const panes = (
    <nav className={c.controls}>
      <button
        aria-label="Notifications"
        onClick={() => {
          choose("All");
          open("Notifications");
        }}
      >
        <Bell size={21} />
        {count > 0 && <sup>{count}</sup>}
      </button>
      <button
        aria-label="Notification settings"
        onClick={() => open("Notification settings")}
      >
        <Settings2 size={21} />
      </button>
    </nav>
  );
  return (
    <main className={c.stage}>
      <title>Sidewave · Messages</title>
      <audio ref={audio} onEnded={() => playingNow(-1)} />
      <div className={c.shell}>
        <header className={c.appbar}>
          <strong>
            <AudioLines size={28} strokeWidth={3} />
            Sidewave
          </strong>
          <div>
            {!local && <a href="/__dev/phase17">Project files</a>}
            <button
              onClick={() => open("Switch listener")}
              aria-label="Switch listener"
            >
              <Avatar id={me} />
              {names[me].split(" ")[0]}
              <ChevronRight size={16} />
            </button>
          </div>
        </header>
        <div className={c.grid} data-chat={show}>
          <aside className={c.inbox}>
            <div className={c.title}>
              <h1>Messages</h1>
              {panes}
            </div>
            <div className={c.tabs}>
              {["All", "Unread"].map((label, i) => (
                <button
                  key={i}
                  aria-pressed={!!i === unread}
                  onClick={() => only(!!i)}
                >
                  {label}
                </button>
              ))}
            </div>
            <div className={c.list}>
              {chats.map(({ id, m, count }) => (
                <button
                  key={id}
                  className={c.contact}
                  aria-current={show && peer === id}
                  onClick={() => choosePeer(id)}
                >
                  <Avatar id={id} />
                  <span>
                    <strong>{names[id]}</strong>
                    <small>
                      {m!.from === me ? "You · " : ""}
                      {m!.text || (m!.clip && title(m!.clip))}
                    </small>
                  </span>
                  <em>
                    {age(m!.at)}
                    {count > 0 && <b>{count}</b>}
                  </em>
                </button>
              ))}
              {!chats.length && <p>You’re all caught up.</p>}
            </div>
            <button
              className={c.switch}
              onClick={() => open("Switch listener")}
            >
              <Users size={17} />
              Switch listener
            </button>
          </aside>
          <section className={c.chat}>
            <header className={c.chatbar}>
              <button
                aria-label="Back to messages"
                onClick={() => display(false)}
              >
                <ArrowLeft size={21} />
              </button>
              <Avatar id={peer} />
              <span>
                <strong>{names[peer]}</strong>
                <small>@{names[peer].toLowerCase().replace(" ", "")}</small>
              </span>
              {panes}
            </header>
            <div
              ref={history}
              className={c.history}
              role="log"
              aria-label="Conversation"
            >
              {messages.map((m) => (
                <div key={m.id} className={c.line} data-out={m.from === me}>
                  <div>
                    {m.clip && card(m.clip)}
                    {m.text && <p>{m.text}</p>}
                    <em>
                      {age(m.at)}
                      {m.from === me &&
                        (m.read ? (
                          <>
                            <CheckCheck size={14} />
                            Seen
                          </>
                        ) : (
                          <>
                            <Check size={14} />
                            Sent
                          </>
                        ))}
                    </em>
                  </div>
                </div>
              ))}
            </div>
            <div className={c.bottom}>
              {clip && card(clip, true)}
              {error && <p>{error}</p>}
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  send();
                }}
              >
                <button
                  type="button"
                  aria-label="Share music"
                  onClick={() => open("Share in this chat")}
                >
                  <Plus size={23} />
                </button>
                <input
                  aria-label="Message"
                  placeholder="Message"
                  maxLength={1500}
                  autoComplete="off"
                  value={draft}
                  onChange={(e) => type(e.target.value)}
                />
                <button aria-label="Send" disabled={!draft.trim() && !clip}>
                  <Send size={19} />
                </button>
              </form>
            </div>
          </section>
        </div>
        <div className={c.foot}>
          <MessageCircle size={16} />
          Guest preview · Open two tabs and switch between Alex and Uma.
          Messages stay in this browser.
        </div>
      </div>
      {drawer && (
        <div
          className={c.backdrop}
          onMouseDown={(e) => {
            if (e.target === e.currentTarget) open("");
          }}
        >
          <dialog
            open
            aria-label={drawer}
            className={c.sheet}
            onKeyDown={(e) => {
              if (e.key === "Escape") open("");
            }}
          >
            <header>
              <h2>{drawer}</h2>
              <button aria-label="Close" onClick={() => open("")}>
                <X size={21} />
              </button>
            </header>
            {drawer === "Switch listener" ? (
              <>
                <p>
                  Choose the other listener in a second tab to see messages
                  arrive and get read receipts.
                </p>
                {[0, 1].map((n) => (
                  <button
                    key={n}
                    className={c.option}
                    onClick={() => {
                      as(n);
                      choosePeer(n === 0 ? 1 : 0);
                    }}
                  >
                    <Avatar id={n} />
                    {names[n]}
                    {me === n && <Check size={18} />}
                  </button>
                ))}
              </>
            ) : drawer === "Share in this chat" ? (
              <>
                <button
                  className={c.option}
                  onClick={() => open("Choose a song")}
                >
                  <Music2 />
                  Song
                  <ChevronRight />
                </button>
                <button
                  className={c.option}
                  onClick={() => open("Share a playlist copy")}
                >
                  <ListMusic />
                  Playlist
                  <ChevronRight />
                </button>
                <button
                  className={c.option}
                  onClick={() => {
                    attach({ kind: "party", n: 0 });
                    open("");
                  }}
                >
                  <Headphones />
                  Listening session
                  <ChevronRight />
                </button>
              </>
            ) : drawer === "Choose a song" ||
              drawer === "Share a playlist copy" ? (
              (drawer === "Choose a song" ? samples : mixes).map((song, n) => {
                const item: Clip = {
                  kind: drawer === "Choose a song" ? "song" : "playlist",
                  n,
                };
                return (
                  <button
                    className={c.option}
                    key={n}
                    onClick={() => {
                      attach(item);
                      open("");
                    }}
                  >
                    <img
                      alt=""
                      src={media["tracks" in song ? song.tracks[0] : n]?.cover}
                    />
                    <span>
                      <strong>{title(item)}</strong>
                      <small>
                        {"tracks" in song
                          ? song.tracks.length + " songs"
                          : song.artist}
                      </small>
                    </span>
                    <Plus size={18} />
                  </button>
                );
              })
            ) : drawer === "Shared playlist" ? (
              <>
                <h3>{mix.name}</h3>
                <p>{mix.tracks.length} songs · From Messages</p>
                {mix.tracks.map((n) => (
                  <div key={n}>{card({ kind: "song", n })}</div>
                ))}
                <button
                  className={c.primary}
                  aria-pressed={saved}
                  onClick={() =>
                    update(
                      (s) =>
                        (s.saved = saved
                          ? s.saved.filter((k) => k !== me + ":" + selected)
                          : [...s.saved, me + ":" + selected]),
                    )
                  }
                >
                  {saved ? <Check /> : <FolderHeart />}
                  {saved ? "Copy saved" : "Save a copy"}
                </button>
              </>
            ) : drawer === "Listening invitation" ? (
              <>
                <h3>Listen together</h3>
                <p>
                  Try the shared queue and live reactions with the demo
                  listeners in this browser.
                </p>
                <a className={c.primary} href={src}>
                  <Headphones size={21} />
                  Open guest session
                </a>
              </>
            ) : drawer === "Notifications" ? (
              <>
                <div className={c.tabs}>
                  {["All", "Unread", "Invites"].map((f) => (
                    <button
                      key={f}
                      aria-pressed={filter === f}
                      onClick={() => choose(f)}
                    >
                      {f}
                    </button>
                  ))}
                </div>
                {count > 0 && (
                  <button
                    className={c.read}
                    onClick={() =>
                      update((s) =>
                        s.items.forEach((m) => {
                          if (incoming(m)) m.seen = true;
                        }),
                      )
                    }
                  >
                    Mark all read
                  </button>
                )}
                {filtered.map((m) => (
                  <button
                    className={c.option}
                    key={m.id}
                    onClick={() => choosePeer(m.from)}
                  >
                    <Avatar id={m.from} />
                    <span>
                      <strong>{names[m.from]}</strong>
                      <small>
                        {m.clip?.kind === "party"
                          ? "Invited you to listen together"
                          : m.clip
                            ? "Shared " + title(m.clip)
                            : "Sent you a message"}
                      </small>
                    </span>
                    {!m.seen && <b>•</b>}
                  </button>
                ))}
                {!filtered.length && <p>You’re all caught up.</p>}
                <button
                  className={c.option}
                  onClick={() => open("Notification settings")}
                >
                  <Settings2 />
                  Notification settings
                  <ChevronRight />
                </button>
              </>
            ) : (
              <>
                <p>
                  Choose which new alerts appear in this browser. Messages still
                  arrive in your conversations.
                </p>
                {[
                  ["all", "Allow notifications"],
                  ["messages", "Messages"],
                  ["parties", "Listening invitations"],
                ].map(([id, label]) => (
                  <button
                    key={id}
                    className={c.toggle}
                    role="switch"
                    disabled={muted("all") && id !== "all"}
                    aria-checked={!muted(id) && !muted("all")}
                    onClick={() =>
                      update(
                        (s) =>
                          (s.muted = muted(id)
                            ? s.muted.filter((k) => k !== me + ":" + id)
                            : [...s.muted, me + ":" + id]),
                      )
                    }
                  >
                    {label}
                    <span />
                  </button>
                ))}
                <p>Apple push alerts require the signed iPhone app.</p>
              </>
            )}
          </dialog>
        </div>
      )}
    </main>
  );
}
