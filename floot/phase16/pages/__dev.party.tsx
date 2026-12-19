import { useEffect, useRef, useState } from "react";
import {
  AudioLines,
  Check,
  ChevronUp,
  ChevronRight,
  Copy,
  Flame,
  Heart,
  ListMusic,
  Music2,
  PartyPopper,
  Pause,
  Play,
  Plus,
  SkipBack,
  SkipForward,
  ThumbsUp,
  Trash2,
  UsersRound,
  Volume2,
  VolumeX,
  X,
  FolderHeart,
  Headphones,
  Radio,
} from "lucide-react";
import { getMedia, samples } from "../endpoints/__dev/player_GET.schema";
import c from "./__dev.party.module.css";

type Listener = "Alex" | "Uma";
type Song = { id: string; n: number; votes: string[] };
type Mix = {
  title: string;
  ids: number[];
  role: "viewer" | "editor";
  status: "sent" | "accepted" | "declined";
};
type Party = {
  code: string;
  queue: Song[];
  index: number;
  ms: number;
  at: number;
  playing: boolean;
  signals: Record<string, { icon: number; at: number }>;
  mix?: Mix;
  shares: Partial<Record<Listener, boolean>>;
};
const key = "sidewave.browser.party16";
const people = ["Alex", "Uma", "Jamie", "Noah"];
const pulses = [Heart, Flame, PartyPopper, Music2];
const labels = ["Love", "Fire", "Applause", "Music"];
const fresh = (): Party => ({
  code: crypto.randomUUID().replaceAll("-", "").slice(0, 10).toUpperCase(),
  queue: [0, 1, 2, 4, 3].map((n, i) => ({
    id: crypto.randomUUID(),
    n,
    votes: i === 2 ? ["Jamie", "Noah"] : i === 1 ? ["Noah"] : [],
  })),
  index: 0,
  ms: 0,
  at: Date.now(),
  playing: false,
  signals: {},
  shares: {},
});
function read(): Party {
  const raw = localStorage.getItem(key);
  if (raw) return JSON.parse(raw);
  const s = fresh();
  localStorage.setItem(key, JSON.stringify(s));
  return s;
}
function advance(input: Party) {
  const s = { ...input },
    now = Date.now();
  if (s.playing) {
    s.ms += Math.max(0, now - s.at);
    while (s.ms >= samples[s.queue[s.index].n].seconds * 1000) {
      s.ms -= samples[s.queue[s.index].n].seconds * 1000;
      if (s.index === s.queue.length - 1) {
        s.playing = false;
        s.ms = 0;
        break;
      }
      s.index++;
    }
  }
  s.at = now;
  return s;
}
function time(ms: number) {
  return (
    "0:" +
    Math.floor(ms / 1000)
      .toString()
      .padStart(2, "0")
  );
}
type Media = Awaited<ReturnType<typeof getMedia>>;
export default function PartyPage() {
  const [media, setMedia] = useState<Media>([]);
  const [party, setParty] = useState<Party>(read);
  const [me, setMe] = useState<Listener>("Alex");
  const [view, setView] = useState("Queue");
  const [modal, setModal] = useState("");
  const [sound, setSound] = useState(false);
  const [message, say] = useState("");
  const [title, name] = useState("After hours");
  const [edit, setEdit] = useState(false);
  const player = useRef<HTMLAudioElement>(null);
  const host = me === "Alex";
  const current = party.queue[party.index];
  const song = samples[current.n];
  const mix = party.mix;
  const shared = mix && (host || mix.status === "accepted");
  const pending = !host && mix?.status === "sent";
  const local =
    location.protocol === "file:" ||
    location.pathname.endsWith("/floot/party.html");
  const modify = (fn: (s: Party) => void) => {
    const next = advance(read());
    fn(next);
    localStorage.setItem(key, JSON.stringify(next));
    setParty(next);
  };
  useEffect(() => {
    let mounted = true;
    const update = () => setParty(advance(read()));
    const t = setInterval(update, 180);
    const cleanup = (data: Media) =>
      data.forEach((m) => {
        URL.revokeObjectURL(m.cover);
        URL.revokeObjectURL(m.audio);
      });
    let blobs: Media = [];
    getMedia()
      .then((data) => {
        if (mounted) {
          blobs = data;
          setMedia(data);
        } else cleanup(data);
      })
      .catch(() => {
        if (mounted) say("Audio unavailable. Refresh to retry.");
      });
    window.addEventListener("storage", update);
    return () => {
      mounted = false;
      cleanup(blobs);
      clearInterval(t);
      window.removeEventListener("storage", update);
    };
  }, []);
  useEffect(() => {
    if (!message) return;
    const t = setTimeout(() => say(""), 3300);
    return () => clearTimeout(t);
  }, [message]);
  useEffect(() => {
    const el = player.current,
      src = media[current.n]?.audio;
    if (!src || !el) return;
    if (el.src !== src) el.src = src;
    if (el.readyState > 0 && Math.abs(el.currentTime - party.ms / 1000) > 0.25)
      el.currentTime = party.ms / 1000;
    if (!sound || !party.playing) {
      if (!el.paused) el.pause();
      return;
    }
    if (el.paused && !el.ended)
      el.play().catch((e) => {
        if (e.name !== "AbortError") {
          setSound(false);
          say("Tap Enable sound to join the music.");
        }
      });
  }, [party, sound, media, current.n]);
  function select(id: string) {
    if (!host) return;
    modify((s) => {
      const i = s.queue.findIndex((t) => t.id === id);
      if (i < 0) return;
      s.index = i;
      s.ms = 0;
      s.playing = true;
    });
    setSound(true);
  }
  function row(t: Song, i: number) {
    const now = i === party.index,
      up = i > party.index,
      track = samples[t.n],
      voted = t.votes.includes(me);
    return (
      <div key={t.id} className={c.row} data-now={now}>
        <button
          className={c.track}
          disabled={!host}
          onClick={() => select(t.id)}
          aria-label={"Play " + track.title}
        >
          <img alt="" src={media[t.n]?.cover} />
          <span>
            <b>{track.title}</b>
            <small>
              {now
                ? party.playing
                  ? "Now playing"
                  : "Selected"
                : up
                  ? t.votes.length +
                    " " +
                    (t.votes.length === 1 ? "vote" : "votes")
                  : "Played"}
            </small>
          </span>
        </button>
        {now && <AudioLines size={20} />}
        {up && (
          <button
            aria-label={
              (voted ? "Remove vote for " : "Vote for ") + track.title
            }
            aria-pressed={voted}
            onClick={() =>
              modify((s) => {
                const pos = s.queue.findIndex((x) => x.id === t.id);
                if (pos <= s.index) return;
                const item = s.queue[pos];
                item.votes = item.votes.includes(me)
                  ? item.votes.filter((v) => v !== me)
                  : [...item.votes, me];
              })
            }
          >
            <ThumbsUp size={17} fill={voted ? "currentColor" : "none"} />
          </button>
        )}
        {host && i > party.index + 1 && (
          <button
            title="Play next"
            aria-label={"Play next " + track.title}
            onClick={() =>
              modify((s) => {
                const pos = s.queue.findIndex((x) => x.id === t.id);
                if (pos > s.index + 1)
                  s.queue.splice(s.index + 1, 0, ...s.queue.splice(pos, 1));
              })
            }
          >
            <ChevronUp size={20} />
          </button>
        )}
        {host && !now && (
          <button
            aria-label={"Remove " + track.title}
            onClick={() =>
              modify((s) => {
                const pos = s.queue.findIndex((x) => x.id === t.id);
                if (pos < 0 || pos === s.index) return;
                s.queue.splice(pos, 1);
                if (pos < s.index) s.index--;
              })
            }
          >
            <Trash2 size={16} />
          </button>
        )}
      </div>
    );
  }
  const signal = (user: string) => {
    const r = party.signals[user];
    if (!r || Date.now() - r.at >= 6500) return null;
    const Icon = pulses[r.icon];
    return (
      <Icon
        size={18}
        aria-label={labels[r.icon]}
        color={["#ff98ba", "#ffaa79", "#ffda78", "#8ae4d4"][r.icon]}
      />
    );
  };
  const live = people.filter((s) => signal(s));
  const offer = pending && (
    <div className={c.offer}>
      <small>Playlist invitation</small>
      <h3>{mix.title}</h3>
      <p>Join as {mix.role === "viewer" ? "a viewer" : "an editor"}.</p>
      {["Accept", "Decline"].map((a, i) => (
        <button
          key={a}
          className={i ? c.light : c.primary}
          onClick={() => {
            modify((s) => {
              if (s.mix?.status === "sent")
                s.mix.status = i ? "declined" : "accepted";
            });
            say(i ? "Invitation declined" : "Added to shared playlists");
            setView("Listeners");
          }}
        >
          {a}
        </button>
      ))}
    </div>
  );
  return (
    <main className={c.stage}>
      <title>Sidewave · Listen together</title>
      <audio ref={player} preload="auto" />
      <div className={c.shell}>
        <header className={c.bar}>
          <strong>
            <AudioLines strokeWidth={3} size={27} />
            Sidewave
          </strong>
          <button
            className={c.identity}
            onClick={() => setModal("Join session")}
          >
            <span>{me[0]}</span>
            {me} · {host ? "Host" : "Guest"}
            <ChevronRight size={16} />
          </button>
        </header>
        <div className={c.grid}>
          <section className={c.deck}>
            <div className={c.meta}>
              <span>
                <Radio size={17} /> Listening together
              </span>
              <button
                aria-label="Copy session code"
                title="Copy session code"
                onClick={async () => {
                  try {
                    await navigator.clipboard.writeText(party.code);
                    say("Session code copied");
                  } catch {
                    say(party.code);
                  }
                }}
              >
                {party.code.slice(0, 5)} {party.code.slice(5)}
                <Copy size={14} />
              </button>
            </div>
            <div className={c.cover} style={{ backgroundColor: song.tint }}>
              {media[current.n] && (
                <img
                  alt={song.title + " artwork"}
                  src={media[current.n].cover}
                />
              )}
            </div>
            <div className={c.song}>
              <div>
                <h1>{song.title}</h1>
                <p>{song.artist}</p>
              </div>
              <button
                aria-label="Show listeners"
                className={c.stack}
                onClick={() => setView("Listeners")}
              >
                {people.map((n, i) => (
                  <span
                    key={n}
                    style={{
                      backgroundColor: [
                        "#d9bdfe",
                        "#f5c9a1",
                        "#92dac5",
                        "#c1ceff",
                      ][i],
                    }}
                  >
                    {n[0]}
                  </span>
                ))}
              </button>
            </div>
            <input
              type="range"
              min={0}
              max={song.seconds * 1000 - 1}
              disabled={!host}
              aria-label="Playback position"
              value={Math.floor(party.ms)}
              style={{
                background:
                  "linear-gradient(to right, #e3cdfd " +
                  party.ms / (song.seconds * 10) +
                  "%, #ffffff38 0)",
              }}
              onChange={(e) => {
                const v = Number(e.target.value);
                modify((s) => {
                  if (s.queue[s.index].id === current.id) s.ms = v;
                });
              }}
            />
            <div className={c.times}>
              <span>{time(party.ms)}</span>
              <span>{time(song.seconds * 1000)}</span>
            </div>
            <div className={c.controls}>
              <button aria-label="Open queue" onClick={() => setView("Queue")}>
                <ListMusic size={22} />
              </button>
              <button
                disabled={!host || !party.index}
                aria-label="Previous track"
                onClick={() => select(party.queue[party.index - 1].id)}
              >
                <SkipBack fill="currentColor" />
              </button>
              <button
                className={c.play}
                disabled={!media.length || !host}
                aria-label={party.playing ? "Pause session" : "Play session"}
                onClick={() => {
                  setSound(true);
                  modify((s) => (s.playing = !s.playing));
                }}
              >
                {party.playing ? (
                  <Pause fill="currentColor" />
                ) : (
                  <Play fill="currentColor" />
                )}
              </button>
              <button
                disabled={!host || party.index + 1 === party.queue.length}
                aria-label="Next track"
                onClick={() => select(party.queue[party.index + 1].id)}
              >
                <SkipForward fill="currentColor" />
              </button>
              <button
                aria-label={sound ? "Mute this device" : "Enable sound"}
                onClick={() => {
                  setSound((v) => !v);
                  say(sound ? "Muted on this device" : "Sound enabled");
                }}
              >
                {sound ? <Volume2 size={22} /> : <VolumeX size={22} />}
              </button>
            </div>
            {!host && (
              <button className={c.mute} onClick={() => setSound(!sound)}>
                {sound ? "Mute this device" : "Enable sound"} · Alex controls
                playback
              </button>
            )}
            <div className={c.signals}>
              {pulses.map((Icon, i) => (
                <button
                  key={i}
                  aria-label={"React with " + labels[i]}
                  onClick={() =>
                    modify((s) => (s.signals[me] = { icon: i, at: Date.now() }))
                  }
                >
                  <Icon
                    size={21}
                    fill={i === 0 || i === 3 ? "currentColor" : "none"}
                  />
                </button>
              ))}
              <span aria-live="polite">
                {live.length
                  ? live.map((s) => (
                      <b key={s}>
                        {signal(s)} {s}
                      </b>
                    ))
                  : "Send a reaction"}
              </span>
            </div>
          </section>
          <section className={c.side}>
            <nav>
              {["Queue", "Listeners", "Friends"].map((v) => (
                <button
                  key={v}
                  aria-pressed={v === view}
                  onClick={() => setView(v)}
                >
                  {v}
                  {v === "Listeners" && pending ? " •" : ""}
                </button>
              ))}
            </nav>
            {offer}
            {view === "Queue" ? (
              <>
                <div className={c.heading}>
                  <h2>Session queue</h2>
                  <button
                    className={c.primary}
                    onClick={() => setModal("Add music")}
                    disabled={party.queue.length >= 40}
                  >
                    <Plus size={16} />
                    Add music
                  </button>
                </div>
                <p>Vote for a song. The host picks what plays next.</p>
                <div className={c.list}>{party.queue.map(row)}</div>
              </>
            ) : view === "Listeners" ? (
              <>
                <h2>4 listening</h2>
                {people.map((user, i) => (
                  <div className={c.row} key={user}>
                    <span className={c.face}>{user[0]}</span>
                    <span>
                      <b>
                        {user}
                        {user === me ? " (you)" : ""}
                      </b>
                      <small>{i ? "Listener" : "Host"}</small>
                    </span>
                    {signal(user)}
                  </div>
                ))}
                {shared && (
                  <button
                    className={c.track}
                    onClick={() => setModal("Shared playlist")}
                  >
                    <FolderHeart />
                    <span>
                      <b>{mix.title}</b>
                      <small>
                        {host
                          ? "Invitation " + mix.status
                          : "Joined as " + mix.role}{" "}
                        · {mix.ids.length} songs
                      </small>
                    </span>
                    <ChevronRight size={17} />
                  </button>
                )}
                {host && (
                  <button
                    className={c.primary}
                    disabled={mix?.status === "sent"}
                    onClick={() => setModal("Save and invite")}
                  >
                    Save and invite
                  </button>
                )}
              </>
            ) : (
              <>
                <h2>Friend activity</h2>
                <p>Sample plays from the last 24 hours.</p>
                {["Uma", "Jamie", "Noah"].map((person, i) => (
                  <button
                    key={person}
                    className={c.track}
                    disabled={party.queue.length >= 40}
                    onClick={() => {
                      modify((s) =>
                        s.queue.push({
                          id: crypto.randomUUID(),
                          n: i + 3,
                          votes: [],
                        }),
                      );
                      say("Added " + samples[i + 3].title);
                    }}
                  >
                    <img alt="" src={media[i + 3]?.cover} />
                    <span>
                      <b>
                        {person} · {[2, 17, 42][i]}m
                      </b>
                      <small>{samples[i + 3].title}</small>
                    </span>
                    <Plus size={18} />
                  </button>
                ))}
                <button
                  role="switch"
                  aria-checked={!!party.shares[me]}
                  className={c.toggle}
                  onClick={() => modify((s) => (s.shares[me] = !s.shares[me]))}
                >
                  Share listening activity <span />
                </button>
                <p>
                  This preview keeps the setting in this browser. In Flutter,
                  only mutual followers can see your latest song.
                </p>
              </>
            )}
            <footer>
              <button onClick={() => setModal("Join session")}>
                <UsersRound size={16} />
                Try another role
              </button>
              {!local && (
                <a href="/__dev/phase16">
                  Project files <ChevronRight size={15} />
                </a>
              )}
            </footer>
          </section>
        </div>
        <p className={c.note}>
          <Headphones size={15} /> Guest preview · Demo listeners and one shared
          room across tabs in this browser.
        </p>
      </div>
      {modal && (
        <dialog
          open
          className={c.modal}
          onKeyDown={(e) => {
            if (e.key === "Escape") setModal("");
          }}
        >
          <div>
            <div className={c.heading}>
              <h2>{modal}</h2>
              <button aria-label="Close" onClick={() => setModal("")}>
                <X size={20} />
              </button>
            </div>
            {modal === "Join session" ? (
              <>
                <p>
                  Open this preview in another tab in the same browser to listen
                  together. Switch roles to vote and respond to invitations.
                </p>
                {(["Alex", "Uma"] as const).map((person) => (
                  <button
                    className={c.track}
                    key={person}
                    onClick={() => {
                      setMe(person);
                      setModal("");
                      setView("Queue");
                      setSound(true);
                    }}
                  >
                    <span className={c.face}>{person[0]}</span>
                    <span>
                      <b>Join as {person}</b>
                      <small>{person === "Alex" ? "Host" : "Listener"}</small>
                    </span>
                    {person === me && <Check size={17} />}
                  </button>
                ))}
              </>
            ) : modal === "Save and invite" ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  if (!title.trim()) return;
                  modify(
                    (s) =>
                      (s.mix = {
                        title: title.trim(),
                        ids: Array.from(new Set(s.queue.map((x) => x.n))),
                        role: edit ? "editor" : "viewer",
                        status: "sent",
                      }),
                  );
                  say("Invitation sent. Join as Uma to respond.");
                  setModal("");
                }}
              >
                <p>
                  Save one copy of each song and invite Uma to your playlist.
                </p>
                <input
                  aria-label="Playlist name"
                  maxLength={60}
                  value={title}
                  onChange={(e) => name(e.target.value)}
                />
                <button
                  type="button"
                  className={c.toggle}
                  role="switch"
                  aria-checked={edit}
                  onClick={() => setEdit(!edit)}
                >
                  Allow editing <span />
                </button>
                <button className={c.primary} disabled={!title.trim()}>
                  Send invitation
                </button>
              </form>
            ) : (
              (modal === "Add music"
                ? samples.map((_, i) => i)
                : (mix?.ids ?? [])
              ).map((n) => (
                <button
                  className={c.track}
                  key={n}
                  disabled={party.queue.length >= 40}
                  onClick={() => {
                    modify((s) => {
                      if (s.queue.length < 40)
                        s.queue.push({ id: crypto.randomUUID(), n, votes: [] });
                    });
                    setModal("");
                    say("Added " + samples[n].title);
                  }}
                >
                  <img alt="" src={media[n]?.cover} />
                  <span>
                    <b>{samples[n].title}</b>
                    <small>{samples[n].artist}</small>
                  </span>
                  <Plus size={18} />
                </button>
              ))
            )}
          </div>
        </dialog>
      )}
      {message && (
        <div role="status" className={c.toast}>
          {message}
        </div>
      )}
    </main>
  );
}
