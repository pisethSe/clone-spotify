import { useEffect, useRef, useState } from "react";
import {
  Moon,
  SlidersHorizontal,
  ChartColumn,
  Mic2,
  ArrowLeft,
  Circle,
  FolderPlus,
  Folder,
  Plus,
  Sparkles,
  Pin,
  Image as ImageIcon,
  ListChecks,
  ArrowDown,
  Search,
  History,
  ArrowUpLeft,
  XCircle,
  ArrowUp,
  ArrowUpRight,
  AudioLines,
  CheckCircle2,
  CirclePlus,
  CircleMinus,
  Undo2,
  Headphones,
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
import styles from "./__dev.listen.module.css";

const genres = [
  "Dream pop",
  "Indie folk",
  "Electronic",
  "R&B",
  "Hip-hop",
  "Ambient",
  "Alt rock",
  "Jazz",
];
const moods = [
  { name: "Focus", ids: [5, 7, 2], tint: "#344f97" },
  { name: "Unwind", ids: [3, 0, 1, 5], tint: "#08664f" },
  { name: "Energy", ids: [6, 4, 2], tint: "#b32958" },
  { name: "Late night", ids: [7, 3, 4, 0], tint: "#69368f" },
];
const norm = (v: string) =>
  v
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/\p{Diacritic}/gu, "")
    .replace(/\s+/g, " ");
const memoryKey = "sidewave.p13.search";
function historyData(): { terms: string[]; paused: boolean } {
  try {
    const stored = JSON.parse(localStorage.getItem(memoryKey) || "null");
    if (
      Array.isArray(stored?.terms) &&
      stored.terms.every(
        (t: unknown) => typeof t === "string" && t.length <= 120,
      )
    )
      return {
        terms: stored.terms.slice(0, 12),
        paused: stored.paused === true,
      };
  } catch {}
  return { terms: [], paused: false };
}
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
  recent: number[];
  hidden: number[];
  mix: number[];
  day: number;
};
const key = "sidewave.p12.preview";
const fresh: Session = {
  name: collections[0].name,
  list: collections[0].ids,
  normal: null,
  current: 0,
  repeat: 0,
  saved: [],
  recent: [],
  hidden: [],
  mix: [],
  day: 0,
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
      ids(v.recent) &&
      ids(v.hidden) &&
      ids(v.mix) &&
      Number.isInteger(v.day) &&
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

function dateKey() {
  const d = new Date();
  return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000;
}

function discover(s: Session, day: number) {
  const available = collections[2].ids.filter((i) => !s.hidden.includes(i));
  const score = (i: number) =>
    (s.saved.includes(i) ? 40 : 0) +
    (s.recent.includes(i) ? 32 - 3 * s.recent.indexOf(i) : 0);
  const home = available.sort((a, b) => score(b) - score(a));
  const rotate = (ids: number[]) => {
    if (!ids.length) return [];
    const offset = day % ids.length;
    return ids.slice(offset).concat(ids.slice(0, offset));
  };
  const known = home.filter((i) => score(i) > 0);
  const familiar = known.slice(0, 1).concat(rotate(known.slice(1)));
  const explore = rotate(home.filter((i) => score(i) === 0));
  const daily = new Set(
    s.day === day ? s.mix.filter((i) => available.includes(i)) : [],
  );
  for (let i = 0; i < home.length; i++) {
    if (i < familiar.length) daily.add(familiar[i]);
    if (i < explore.length) daily.add(explore[i]);
  }
  return { home, daily: Array.from(daily).slice(0, 6) };
}
type Rule = "Saved releases" | "Recently played" | "Artists you follow";
const rules: Rule[] = [
  "Saved releases",
  "Recently played",
  "Artists you follow",
];
type Personal = {
  id: string;
  name: string;
  ids: number[];
  pin?: boolean;
  folder?: string;
  cover?: number;
  rule?: Rule;
};
type Shelf = {
  folders: string[];
  lists: Personal[];
  sort: string;
  followed: number[];
};
const shelfKey = "sidewave.personal.v14";
function readShelf(): Shelf {
  try {
    const v = JSON.parse(localStorage.getItem(shelfKey) || "null");
    if (
      v &&
      Array.isArray(v.folders) &&
      Array.isArray(v.followed) &&
      Array.isArray(v.lists) &&
      v.lists.every(
        (p: Personal) => Array.isArray(p.ids) && p.ids.every((i) => samples[i]),
      )
    )
      return v;
  } catch {}
  return {
    folders: ["Road trips", "Weekends"],
    sort: "Newest first",
    followed: [0, 2, 3],
    lists: [
      {
        id: "night",
        name: "Night drive",
        ids: [0, 2, 4, 7],
        pin: true,
        folder: "Road trips",
        cover: 4,
      },
      {
        id: "slow",
        name: "Slow mornings",
        ids: [1, 3, 5, 6],
        folder: "Weekends",
        cover: 3,
      },
      {
        id: "favs",
        name: "On my radar",
        ids: [],
        rule: "Artists you follow",
        cover: 2,
      },
    ],
  };
}
function resolveList(p: Personal, s: Session, lib: Shelf) {
  return p.rule === rules[0]
    ? [...s.saved].reverse()
    : p.rule === rules[1]
      ? s.recent
      : p.rule === rules[2]
        ? lib.followed
        : p.ids;
}
type PanelMode =
  | "home"
  | "detail"
  | "folder"
  | "playlist"
  | "edit"
  | "manage"
  | "cover"
  | "place"
  | "select"
  | "copy"
  | "move"
  | "remove"
  | "delete"
  | "deleteFolder"
  | "add"
  | "artists";
const countLabel = (n: number, unit: string) =>
  n + " " + unit + (n === 1 ? "" : "s");
function LibraryPanel({
  lib,
  saveLib,
  session,
  media,
  start,
}: {
  lib: Shelf;
  saveLib: (lib: Shelf) => void;
  session: Session;
  media: { cover: string }[];
  start: (p: Personal, ids: number[], i: number) => void;
}) {
  const [mode, go] = useState<PanelMode>("home");
  const [q, query] = useState("");
  const [filter, selectFilter] = useState("All");
  const [folder, openFolder] = useState("");
  const [id, choose] = useState("");
  const [title, rename] = useState("");
  const [rule, setRule] = useState<Rule | undefined>();
  const [selected, set] = useState<number[]>([]);
  const [editingFolder, editFolder] = useState("");
  const current = lib.lists.find((p) => p.id === id);
  const matches = (p: Personal) => resolveList(p, session, lib);
  const list = current ? matches(current) : [];
  const update = (p: Partial<Personal>, next: PanelMode = "detail") => {
    saveLib({
      ...lib,
      lists: lib.lists.map((t) => (t.id === id ? { ...t, ...p } : t)),
    });
    go(next);
  };
  const home = () => {
    go("home");
    choose("");
    set([]);
  };
  const visible = lib.lists
    .filter(
      (p) =>
        (!folder || folder === p.folder) &&
        (filter === "All" ||
          (filter === "Smart" && p.rule) ||
          (filter === "Pinned" && p.pin) ||
          (filter === "Manual" && !p.rule)) &&
        norm(
          [
            p.name,
            p.folder,
            ...matches(p).map((i) =>
              [samples[i].title, samples[i].artist, genres[i]].join(" "),
            ),
          ].join(" "),
        ).includes(norm(q)),
    )
    .sort(
      (a, b) =>
        Number(!!b.pin) - Number(!!a.pin) ||
        (lib.sort === "Playlist name"
          ? a.name.localeCompare(b.name)
          : lib.sort === "Most tracks"
            ? matches(b).length - matches(a).length
            : 0),
    );
  const art = (p: Personal, size = 54) => {
    const i = p.cover ?? matches(p)[0];
    return i == null ? (
      <span className={styles.blankArt} style={{ width: size, height: size }}>
        <ListMusic size={size * 0.48} />
      </span>
    ) : (
      <img width={size} height={size} src={media[i].cover} alt="" />
    );
  };
  const newFolder = (prev = "") => {
    editFolder(prev);
    rename(prev);
    go("folder");
  };
  const newList = (r?: Rule) => {
    rename("");
    setRule(r);
    go("playlist");
  };
  const back = () =>
    go(
      mode === "folder" || mode === "playlist" || mode === "detail"
        ? "home"
        : mode === "move" || mode === "copy" || mode === "remove"
          ? "select"
          : mode === "deleteFolder"
            ? "folder"
            : mode === "artists"
              ? current
                ? "edit"
                : "playlist"
              : mode === "cover" || mode === "place" || mode === "delete"
                ? "manage"
                : "detail",
    );
  const toggle = (i: number) =>
    set(
      selected.includes(i) ? selected.filter((j) => j !== i) : [...selected, i],
    );
  const embed = (i: number) => (
    <>
      <img src={media[i].cover} alt="" width="46" height="46" />
      <span>
        <b>{samples[i].title}</b>
        <small>{samples[i].artist}</small>
      </span>
    </>
  );
  const choices = (ids: number[]) =>
    ids.map((i) => (
      <button
        className={styles.libRow}
        key={i}
        aria-pressed={selected.includes(i)}
        onClick={() => toggle(i)}
      >
        {embed(i)}
        {selected.includes(i) ? <CheckCircle2 /> : <Circle />}
      </button>
    ));
  const invalid =
    !title.trim() ||
    (mode === "folder" &&
      lib.folders.some((x) => x !== editingFolder && norm(x) === norm(title)));
  const toc = mode === "home";
  return (
    <div key={mode} className={[styles.scroller, styles.library].join(" ")}>
      {!toc && (
        <button className={styles.libBack} onClick={back}>
          <ArrowLeft size={18} />
          Back
        </button>
      )}
      {toc && (
        <>
          <div className={styles.libLine}>
            <h2>Playlists</h2>
            <button aria-label="New folder" onClick={() => newFolder()}>
              <FolderPlus size={22} />
            </button>
            <button aria-label="New playlist" onClick={() => newList()}>
              <Plus size={23} />
            </button>
          </div>
          <label className={styles.libField}>
            <Search size={19} />
            <input
              type="search"
              aria-label="Find in playlists"
              placeholder="Find in playlists"
              value={q}
              onChange={(e) => query(e.target.value)}
            />
          </label>
          <div className={styles.libChips}>
            {["All", "Pinned", "Smart", "Manual"].map((f) => (
              <button
                key={f}
                aria-pressed={filter === f}
                onClick={() => selectFilter(f)}
              >
                {f}
              </button>
            ))}
          </div>
          <div className={styles.libLine}>
            <h3>Folders</h3>
            <button onClick={() => newList(rules[0])}>
              <Sparkles size={16} />
              Smart playlist
            </button>
          </div>
          <div className={styles.folderStrip}>
            {lib.folders.map((f) => (
              <div key={f} data-active={folder === f}>
                <button
                  className={styles.folderBtn}
                  aria-pressed={folder === f}
                  onClick={() => openFolder(folder === f ? "" : f)}
                >
                  <Folder fill="currentColor" size={27} />
                  <b>{f}</b>
                  <small>
                    {countLabel(
                      lib.lists.filter((p) => p.folder === f).length,
                      "playlist",
                    )}
                  </small>
                </button>
                <button
                  className={styles.manageFolder}
                  aria-label={"Manage " + f}
                  onClick={() => newFolder(f)}
                >
                  <MoreHorizontal size={20} />
                </button>
              </div>
            ))}
            {!lib.folders.length && (
              <button onClick={() => newFolder()}>New folder</button>
            )}
          </div>
          <div className={styles.libLine}>
            <h3>{folder || "Playlists"}</h3>
            {folder && (
              <button aria-label="Clear folder" onClick={() => openFolder("")}>
                <X size={18} />
              </button>
            )}
            <select
              aria-label="Sort playlists"
              value={lib.sort}
              onChange={(e) => saveLib({ ...lib, sort: e.target.value })}
            >
              {["Newest first", "Playlist name", "Most tracks"].map((s) => (
                <option key={s}>{s}</option>
              ))}
            </select>
          </div>
          {!visible.length && <p>No matching playlists.</p>}
          {visible.map((p) => (
            <div className={styles.personal} key={p.id}>
              <button
                className={styles.libRow}
                onClick={() => {
                  choose(p.id);
                  go("detail");
                }}
              >
                {art(p)}
                <span>
                  <b>{p.name}</b>
                  <small>
                    {[
                      p.pin ? "Pinned" : "",
                      p.rule ? "Smart" : "",
                      p.folder,
                      countLabel(matches(p).length, "track"),
                    ]
                      .filter(Boolean)
                      .join(" · ")}
                  </small>
                </span>
              </button>
              <button
                aria-label={"Organize " + p.name}
                onClick={() => {
                  choose(p.id);
                  go("manage");
                }}
              >
                <MoreHorizontal />
              </button>
            </div>
          ))}
        </>
      )}
      {mode === "folder" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (invalid) return;
            const value = title.trim();
            saveLib({
              ...lib,
              folders: editingFolder
                ? lib.folders.map((f) => (f === editingFolder ? value : f))
                : [value, ...lib.folders],
              lists: lib.lists.map((p) =>
                editingFolder && p.folder === editingFolder
                  ? { ...p, folder: value }
                  : p,
              ),
            });
            if (editingFolder && folder === editingFolder) openFolder(value);
            home();
          }}
        >
          <h2>{editingFolder ? "Rename folder" : "New folder"}</h2>
          <label className={styles.libField}>
            <Folder size={19} />
            <input
              aria-label="Folder name"
              maxLength={60}
              placeholder="Folder name"
              value={title}
              onChange={(e) => rename(e.target.value)}
            />
          </label>
          {invalid && title.trim() && <p>This name is already in use.</p>}
          <button className={styles.libPrimary} disabled={invalid}>
            {editingFolder ? "Save" : "Create"}
          </button>
          {editingFolder && (
            <button
              type="button"
              className={styles.libAction}
              onClick={() => go("deleteFolder")}
            >
              <Trash2 size={20} />
              Delete folder
            </button>
          )}
        </form>
      )}
      {mode === "deleteFolder" && (
        <>
          <h2>Delete folder?</h2>
          <p>Your playlists will stay in your library.</p>
          <button
            className={styles.libPrimary}
            onClick={() => {
              saveLib({
                ...lib,
                folders: lib.folders.filter((f) => f !== editingFolder),
                lists: lib.lists.map((p) =>
                  p.folder === editingFolder ? { ...p, folder: undefined } : p,
                ),
              });
              if (folder === editingFolder) openFolder("");
              home();
            }}
          >
            Delete
          </button>
        </>
      )}
      {(mode === "playlist" || mode === "edit") && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            const name = title.trim() || rule;
            if (!name) return;
            if (mode === "edit") {
              update({ name, rule });
              return;
            }
            const p = {
              id: crypto.randomUUID(),
              name,
              rule,
              ids: [],
              folder: folder || undefined,
            };
            saveLib({ ...lib, lists: [p, ...lib.lists] });
            choose(p.id);
            go("detail");
            query("");
            selectFilter("All");
          }}
        >
          <h2>
            {mode === "edit"
              ? "Edit playlist"
              : rule
                ? "Smart playlist"
                : "New playlist"}
          </h2>
          <label className={styles.libField}>
            <input
              aria-label="Playlist name"
              maxLength={60}
              value={title}
              placeholder={rule || "Playlist name"}
              onChange={(e) => rename(e.target.value)}
            />
          </label>
          {rule && (
            <>
              <h3>Update automatically</h3>
              {rules.map((r) => (
                <button
                  key={r}
                  type="button"
                  className={styles.libAction}
                  aria-pressed={r === rule}
                  onClick={() => setRule(r)}
                >
                  {rule === r ? <CheckCircle2 /> : <Circle />}
                  {r}
                </button>
              ))}
              {rule === rules[2] && (
                <button
                  type="button"
                  className={styles.libAction}
                  onClick={() => go("artists")}
                >
                  Choose artists
                </button>
              )}
            </>
          )}
          <button className={styles.libPrimary} disabled={invalid && !rule}>
            {mode === "edit" ? "Save changes" : "Create playlist"}
          </button>
          {rule && (
            <>
              <h3>Preview</h3>
              {matches({ name: "", id: "", ids: [], rule }).map((i) => (
                <div key={i} className={styles.libRow}>
                  {embed(i)}
                </div>
              ))}
              {!matches({ name: "", id: "", ids: [], rule }).length && (
                <p>New matches will appear here.</p>
              )}
            </>
          )}
        </form>
      )}
      {mode === "artists" && (
        <>
          <h2>Artists you follow</h2>
          {samples.map((s, i) => (
            <button
              className={styles.libAction}
              key={i}
              aria-pressed={lib.followed.includes(i)}
              onClick={() =>
                saveLib({
                  ...lib,
                  followed: lib.followed.includes(i)
                    ? lib.followed.filter((j) => j !== i)
                    : [...lib.followed, i],
                })
              }
            >
              {lib.followed.includes(i) ? <CheckCircle2 /> : <Circle />}
              {s.artist}
            </button>
          ))}
          <button className={styles.libPrimary} onClick={back}>
            Done
          </button>
        </>
      )}
      {current && (
        <>
          {mode === "detail" && (
            <>
              <div className={styles.libHero}>
                {art(current, 138)}
                <h2>{current.name}</h2>
                <p>
                  {[
                    current.rule,
                    current.folder,
                    countLabel(list.length, "track"),
                  ]
                    .filter(Boolean)
                    .join(" · ")}
                </p>
              </div>
              <div className={styles.libLine}>
                {!current.rule && (
                  <button
                    onClick={() => {
                      set([]);
                      go("add");
                    }}
                  >
                    <ListPlus size={20} />
                    Add tracks
                  </button>
                )}
                <button
                  aria-label="Organize playlist"
                  onClick={() => go("manage")}
                >
                  <MoreHorizontal />
                </button>
                <button
                  disabled={!list.length}
                  aria-label="Select tracks"
                  onClick={() => {
                    set([]);
                    go("select");
                  }}
                >
                  <ListChecks />
                </button>
                <button
                  className={styles.startList}
                  disabled={!list.length}
                  aria-label="Play playlist"
                  onClick={() => start(current, list, list[0])}
                >
                  <Play fill="currentColor" size={21} />
                </button>
              </div>
              {!list.length && (
                <p>
                  {current.rule
                    ? "New matches will appear here."
                    : "Add tracks to get started."}
                </p>
              )}
              {list.map((i) => (
                <button
                  key={i}
                  className={styles.libRow}
                  aria-label={"Play " + samples[i].title}
                  onClick={() => start(current, list, i)}
                >
                  {embed(i)}
                  <Play size={17} />
                </button>
              ))}
            </>
          )}
          {mode === "manage" && (
            <>
              <h2>{current.name}</h2>
              <button
                className={styles.libAction}
                onClick={() => {
                  update({ pin: !current.pin });
                  home();
                }}
              >
                <Pin />
                {current.pin ? "Unpin playlist" : "Pin playlist"}
              </button>
              <button className={styles.libAction} onClick={() => go("place")}>
                <Folder />
                Move to folder
              </button>
              <button className={styles.libAction} onClick={() => go("cover")}>
                <ImageIcon />
                Change cover
              </button>
              <button
                className={styles.libAction}
                onClick={() => {
                  rename(current.name);
                  setRule(current.rule);
                  go("edit");
                }}
              >
                <ListMusic />
                {current.rule ? "Edit rule" : "Rename playlist"}
              </button>
              <button className={styles.libAction} onClick={() => go("delete")}>
                <Trash2 />
                Delete playlist
              </button>
            </>
          )}
          {mode === "place" && (
            <>
              <h2>Move to folder</h2>
              {["", ...lib.folders].map((f) => (
                <button
                  key={f}
                  className={styles.libAction}
                  aria-pressed={(current.folder || "") === f}
                  onClick={() => {
                    update({ folder: f || undefined });
                    openFolder("");
                    home();
                  }}
                >
                  <Folder />
                  {f || "Unfiled"}
                </button>
              ))}
            </>
          )}
          {mode === "cover" && (
            <>
              <h2>Change cover</h2>
              <button
                className={styles.libAction}
                onClick={() => update({ cover: undefined })}
              >
                Automatic
              </button>
              <div className={styles.artPicker}>
                {samples.map((s, i) => (
                  <button
                    key={i}
                    aria-label={"Use " + s.title + " cover"}
                    aria-pressed={current.cover === i}
                    onClick={() => update({ cover: i })}
                  >
                    <img src={media[i].cover} alt="" />
                  </button>
                ))}
              </div>
            </>
          )}
          {mode === "delete" && (
            <>
              <h2>Delete playlist?</h2>
              <p>{current.name} will be removed from your library.</p>
              <button
                className={styles.libPrimary}
                onClick={() => {
                  saveLib({
                    ...lib,
                    lists: lib.lists.filter((p) => p.id !== id),
                  });
                  home();
                }}
              >
                Delete
              </button>
            </>
          )}
          {mode === "add" && (
            <>
              <h2>Add tracks</h2>
              {choices(
                samples.map((_, i) => i).filter((i) => !list.includes(i)),
              )}
              {list.length === samples.length && (
                <p>All tracks are already in this playlist.</p>
              )}
              <button
                disabled={!selected.length}
                className={styles.libPrimary}
                onClick={() => update({ ids: [...list, ...selected] })}
              >
                Add selected
              </button>
            </>
          )}
          {mode === "select" && (
            <>
              <div className={styles.libLine}>
                <h3>{selected.length} selected</h3>
                <button
                  onClick={() =>
                    set(selected.length === list.length ? [] : list)
                  }
                >
                  {selected.length === list.length
                    ? "Clear selection"
                    : "Select all"}
                </button>
              </div>
              {choices(list)}
              <div className={styles.libChips}>
                <button disabled={!selected.length} onClick={() => go("copy")}>
                  Copy
                </button>
                {!current.rule && (
                  <>
                    <button
                      disabled={!selected.length}
                      onClick={() => go("move")}
                    >
                      Move
                    </button>
                    <button
                      disabled={!selected.length}
                      onClick={() => go("remove")}
                    >
                      Remove
                    </button>
                  </>
                )}
              </div>
            </>
          )}
          {mode === "remove" && (
            <>
              <h2>Remove selected tracks?</h2>
              <p>This only removes them from this playlist.</p>
              <button
                className={styles.libPrimary}
                onClick={() =>
                  update({ ids: list.filter((i) => !selected.includes(i)) })
                }
              >
                Remove
              </button>
            </>
          )}
          {(mode === "move" || mode === "copy") && (
            <>
              <h2>{mode === "move" ? "Move" : "Copy"} to playlist</h2>
              {!lib.lists.some((p) => p.id !== id && !p.rule) && (
                <p>Create another manual playlist first.</p>
              )}
              {lib.lists
                .filter((p) => p.id !== id && !p.rule)
                .map((p) => (
                  <button
                    className={styles.libRow}
                    key={p.id}
                    onClick={() => {
                      const ordered = list.filter((i) => selected.includes(i));
                      saveLib({
                        ...lib,
                        lists: lib.lists.map((t) =>
                          t.id === p.id
                            ? {
                                ...t,
                                ids: [...new Set([...t.ids, ...ordered])],
                              }
                            : t.id === id && mode === "move"
                              ? {
                                  ...t,
                                  ids: list.filter((i) => !ordered.includes(i)),
                                }
                              : t,
                        ),
                      });
                      go("detail");
                    }}
                  >
                    {art(p)}
                    <b>{p.name}</b>
                  </button>
                ))}
            </>
          )}
        </>
      )}
    </div>
  );
}

type Effects = { mode: string; fade: number; bands: number[] };
const eqPresets = {
  Flat: [0, 0, 0],
  "Bass boost": [5, 0, -1],
  Acoustic: [2, -2, 3],
  Vocal: [-2, 4, 1],
};
const defaultEffects: Effects = {
  mode: "Standard",
  fade: 1000,
  bands: [0, 0, 0],
};
function loadEffects(): Effects {
  try {
    const v = JSON.parse(localStorage.getItem("sidewave.effects") || "null");
    if (
      v &&
      ["Standard", "Gapless", "Crossfade"].includes(v.mode) &&
      v.fade >= 250 &&
      v.fade <= 2000 &&
      v.bands.length === 3 &&
      v.bands.every((n: number) => Number.isInteger(n) && Math.abs(n) <= 6)
    )
      return v;
  } catch {}
  return defaultEffects;
}
function loadLog(): { id: number; at: number }[] {
  try {
    const v = JSON.parse(localStorage.getItem("sidewave.plays") || "null");
    if (Array.isArray(v))
      return v
        .filter(
          (row) =>
            Number.isInteger(row.id) &&
            samples[row.id] &&
            Number.isFinite(row.at),
        )
        .slice(0, 200);
  } catch {}
  return [];
}
const cueSheet: Record<string, string[]> = {
  "violet-skies": [
    "Streetlights bloom",
    "In the rearview glass",
    "Violet skies",
    "And the miles roll past",
  ],
  "the-long-way": [
    "Leave the map",
    "By the garden gate",
    "Take the long way",
    "We can stay out late",
  ],
  "glass-hours": [
    "Hands on the dial",
    "Glass hours glow",
    "Hold still a while",
    "Then let it go",
  ],
  "soft-tides": [
    "Slow like the water",
    "Warm on the sand",
    "Soft tides returning",
    "To the palm of my hand",
  ],
  "night-service": [
    "Last train humming",
    "Silver on the tracks",
    "Keep the night running",
    "Till the daylight comes back",
  ],
  "open-window": [
    "Open the window",
    "Let the rain in",
    "Breathe for a moment",
    "Start over again",
  ],
  "after-the-bridge": [
    "Out past the bridge",
    "We turn to the sun",
    "Over the ridge",
    "Two shadows run",
  ],
  "blue-hour": [
    "The boats drift home",
    "The city turns blue",
    "One quiet hour",
    "Just the harbor and you",
  ],
};
export default function Player() {
  const [session, setSession] = useState(initial);
  const [media, setMedia] = useState<{ audio: string; cover: string }[]>([]);
  const [failed, fail] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [elapsed, setTime] = useState(0);
  const [showQueue, setQueue] = useState(false);
  const [forYou, setForYou] = useState(false);
  const [searching, setSearching] = useState(false);
  const [library, setLibrary] = useState(true);
  const [shelf, setShelf] = useState(readShelf);
  useEffect(() => {
    try {
      localStorage.setItem(shelfKey, JSON.stringify(shelf));
    } catch {}
  }, [shelf]);
  const [term, update] = useState("");
  const [filter, setFilter] = useState("All");
  const [memory, remember] = useState(historyData);
  const [historyOpen, showHistory] = useState(false);
  const [clearOpen, confirmClear] = useState(false);
  const [group, chooseGroup] = useState<{ name: string; ids: number[] } | null>(
    null,
  );
  const box = useRef<HTMLInputElement>(null);
  useEffect(() => {
    try {
      localStorage.setItem(memoryKey, JSON.stringify(memory));
    } catch {}
  }, [memory]);
  function record(text: string) {
    const t = text.trim();
    if (t && !memory.paused)
      remember((s) => ({
        ...s,
        terms: [t, ...s.terms.filter((x) => norm(x) !== norm(t))].slice(0, 12),
      }));
  }
  function find(text: string, submitted = false) {
    chooseGroup(null);
    showHistory(false);
    confirmClear(false);
    update(text);
    setFilter("All");
    if (submitted) {
      record(text);
      box.current?.blur();
    }
  }
  function explore(group: { name: string; ids: number[] }) {
    record(term);
    chooseGroup(group);
    box.current?.blur();
  }
  function startGroup(g: { name: string; ids: number[] }, id: number) {
    if (name === g.name && current === id) toggle();
    else play(id, { ...session, name: g.name, list: g.ids, normal: null });
  }

  const [showHidden, setHidden] = useState(false);
  const [showRecent, setRecent] = useState(false);
  const [day, setDay] = useState(dateKey);
  useEffect(() => {
    const update = () => setDay(dateKey());
    const timer = window.setInterval(update, 30000);
    window.addEventListener("focus", update);
    return () => {
      window.clearInterval(timer);
      window.removeEventListener("focus", update);
    };
  }, []);
  const { home, daily } = discover(session, day);
  const { hidden, recent } = session;
  const activeMix =
    session.name === "Daily Mix" &&
    (session.normal ?? session.list).join(",") === daily.join(",");
  function beginMix(id: number) {
    if (activeMix && session.current === id) toggle();
    else
      play(id, {
        ...session,
        day,
        mix: daily,
        list: daily,
        normal: null,
        name: "Daily Mix",
      });
  }
  function feedback(id: number) {
    const isHidden = hidden.includes(id);
    setSession((s) => ({
      ...s,
      hidden: isHidden ? s.hidden.filter((i) => i !== id) : [...s.hidden, id],
    }));
    if (isHidden && hidden.length === 1) setHidden(false);
    say(
      isHidden ? "Restored to recommendations" : "Hidden from recommendations",
    );
  }
  function save(id: number) {
    setSession((s) => ({
      ...s,
      saved: s.saved.includes(id)
        ? s.saved.filter((i) => i !== id)
        : [...s.saved, id],
    }));
  }
  function replay(id: number) {
    if (current === id) toggle();
    else if (list.includes(id)) play(id);
    else
      play(id, {
        ...session,
        list: collections[2].ids,
        normal: null,
        name: "All samples",
      });
  }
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
  const [panel, open] = useState("Lyrics");
  const [effects, configure] = useState(loadEffects);
  const [log, updateLog] = useState(loadLog);
  const [weekly, setWeekly] = useState(true);
  const [deadline, setDeadline] = useState(0);
  const [custom, minutes] = useState(15);
  const [now, tick] = useState(Date.now);
  const [length, measured] = useState(0);
  const duration = length || track.seconds;
  const deck = useRef<SidewaveMixer | null>(null);
  const mixed = useRef<{ spans: number[][]; ids: number[]; at: number } | null>(
    null,
  );
  const loading = useRef(false);
  const isMixed =
    effects.mode !== "Standard" || effects.bands.some((n) => n !== 0);
  const end = deadline === -1;
  const active = useRef<number | null>(null);
  function logPlay(id: number) {
    if (active.current === id) return;
    active.current = id;
    setSession((s) => ({
      ...s,
      recent: [id, ...s.recent.filter((i) => i !== id)],
    }));
    updateLog((s) => [{ id, at: Date.now() }, ...s].slice(0, 200));
  }
  useEffect(() => {
    try {
      localStorage.setItem("sidewave.effects", JSON.stringify(effects));
    } catch {}
  }, [effects]);
  useEffect(() => {
    try {
      localStorage.setItem("sidewave.plays", JSON.stringify(log));
    } catch {}
  }, [log]);
  useEffect(
    () => () => {
      version.current++;
      void deck.current?.command("close", "{}");
    },
    [],
  );
  function stopAudio() {
    ++version.current;
    loading.current = false;
    if (mixed.current || deck.current) deck.current?.stop();
    mixed.current = null;
    audio.current?.pause();
    setPlaying(false);
  }
  function launch(
    s: Session,
    id: number,
    at = 0,
    freshPlay = true,
    fx = effects,
    stopAtEnd = end,
  ) {
    const node = audio.current;
    if (!node || !media[id]) return;
    stopAudio();
    const token = version.current;
    if (freshPlay) active.current = null;
    setTime(at);
    measured(0);
    setSession({ ...s, current: id });
    const failed = () => {
      if (version.current === token) {
        stopAudio();
        say("Couldn’t load audio. Try standard playback with a flat EQ.");
      }
    };
    if (fx.mode === "Standard" && !fx.bands.some((n) => n !== 0)) {
      if (node.src !== media[id].audio) node.src = media[id].audio;
      node.currentTime = at;
      node.playbackRate = speed;
      node.play().catch(failed);
      return;
    }
    const ids =
      fx.mode === "Standard" || stopAtEnd || s.repeat === 2
        ? [id]
        : s.list.slice(s.list.indexOf(id));
    const engine = (deck.current ??= new SidewaveMixer());
    loading.current = true;
    setPlaying(true);
    engine
      .load({
        ids: ids.map(String),
        urls: ids.map((i) => media[i].audio),
        speed,
        at: at * 1000,
        fade: fx.mode === "Crossfade" ? fx.fade : 0,
        bands: fx.bands,
      })
      .then((spans) => {
        if (token !== version.current || !spans.length) return;
        loading.current = false;
        mixed.current = { ids, spans, at: 0 };
        measured(spans[0][1] / 1000);
        logPlay(id);
      })
      .catch(failed);
  }
  function play(id: number, tracks?: Session) {
    setMenu(null);
    launch(tracks || session, id);
  }
  function toggle() {
    if (playing) {
      stopAudio();
      return;
    }
    launch(session, current, elapsed, false);
  }
  function seek(value: number) {
    const t = Math.max(0, Math.min(value, duration));
    setTime(t);
    if (playing && isMixed) launch(session, current, t, false);
    else if (
      audio.current &&
      !isMixed &&
      audio.current.src === media[current].audio
    )
      audio.current.currentTime = t;
  }
  function adjust(patch: Partial<Effects>) {
    const value = { ...effects, ...patch };
    configure(value);
    if (!playing) return;
    if (
      mixed.current &&
      value.mode === effects.mode &&
      value.fade === effects.fade &&
      (value.mode !== "Standard" || value.bands.some((n) => n !== 0))
    )
      deck.current?.tone(value.bands);
    else launch(session, current, elapsed, false, value);
  }
  function sleep(value: number) {
    setDeadline(value);
    if (playing && isMixed && end !== (value === -1))
      launch(session, current, elapsed, false, effects, value === -1);
  }
  useEffect(() => {
    if (!playing && deadline <= 0) return;
    const interval = window.setInterval(
      () => {
        const t = Date.now();
        if (deadline > 0) {
          tick(t);
          if (t >= deadline) {
            stopAudio();
            setDeadline(0);
            say("Sleep timer ended");
            return;
          }
        }
        const m = mixed.current;
        if (!m || !deck.current) return;
        const pos = deck.current.position();
        let i = m.at;
        while (i + 1 < m.spans.length && pos >= m.spans[i + 1][0]) i++;
        if (i !== m.at) {
          m.at = i;
          const id = m.ids[i];
          setSession((s) => ({ ...s, current: id }));
          measured(m.spans[i][1] / 1000);
          logPlay(id);
        }
        const offset = pos - m.spans[i][0];
        setTime(offset / 1000);
        if (offset >= m.spans[i][1] - 0.01) {
          stopAudio();
          move(1, true);
        }
      },
      playing ? 50 : 500,
    );
    return () => clearInterval(interval);
  });
  const orderKey = session.list.join(",") + "-" + session.repeat;
  useEffect(() => {
    if (mixed.current) launch(session, current, elapsed, false);
  }, [orderKey]);
  function tool(tab: string) {
    open(tab);
    setQueue(true);
  }
  function controls() {
    const lines = cueSheet[track.file] || [];
    const line = Math.min(3, Math.floor((elapsed * 4) / duration));
    const counts = new Map<number, number>();
    const daily = [0, 0, 0, 0, 0, 0, 0];
    let total = 0;
    for (const row of log) {
      const d = new Date(row.at);
      const days = Math.floor(
        (dateKey() * 86400000 -
          Date.UTC(d.getFullYear(), d.getMonth(), d.getDate())) /
          86400000,
      );
      if (days < 0 || (weekly && days >= 7)) continue;
      total++;
      if (days < 7) daily[6 - days]++;
      counts.set(row.id, (counts.get(row.id) || 0) + 1);
    }
    const ranking = Array.from(counts.entries()).sort((a, b) => b[1] - a[1]);
    const tabNames = ["Lyrics", "Sound", "Timer", "Stats"];
    return (
      <div className={styles.panel}>
        <div className={styles.toolTabs}>
          {tabNames.map((t) => (
            <button key={t} aria-pressed={panel === t} onClick={() => open(t)}>
              {t}
            </button>
          ))}
          <button
            aria-label="Close listening tools"
            onClick={() => {
              open("");
              setQueue(false);
            }}
          >
            <X size={21} />
          </button>
        </div>
        <div className={styles.tools} key={panel}>
          {panel === "Lyrics" && (
            <>
              <div className={styles.mini}>
                <img src={media[current].cover} alt="" />
                <div>
                  <b>{track.title}</b>
                  <small>{track.artist}</small>
                </div>
                <button
                  aria-label={playing ? "Pause lyrics" : "Play lyrics"}
                  onClick={toggle}
                >
                  {playing ? <Pause /> : <Play />}
                </button>
              </div>
              <div
                className={styles.lyricCard}
                style={{ background: track.tint }}
              >
                <strong>Demo lyrics</strong>
                {lines.map((v, i) => (
                  <button
                    key={i}
                    aria-current={line === i}
                    onClick={() => seek((i * duration) / lines.length)}
                  >
                    {v}
                  </button>
                ))}
                <progress max={duration} value={elapsed} />
              </div>
              <p>
                Tap a line to seek. These original demo lines accompany an
                instrumental sample.
              </p>
            </>
          )}
          {panel === "Sound" && (
            <>
              <div className={styles.libLine}>
                <h3>Track transitions</h3>
                <button onClick={() => adjust(defaultEffects)}>Reset</button>
              </div>
              <div className={styles.libChips}>
                {["Standard", "Gapless", "Crossfade"].map((mode) => (
                  <button
                    key={mode}
                    aria-pressed={effects.mode === mode}
                    onClick={() => adjust({ mode })}
                  >
                    {mode}
                  </button>
                ))}
              </div>
              <div className={styles.envelope}>
                <svg viewBox="0 0 300 62" aria-hidden="true">
                  {[0, 1].map((side) => {
                    const span =
                      effects.mode === "Standard"
                        ? -8
                        : effects.mode === "Gapless"
                          ? 0
                          : effects.fade / 32;
                    return Array.from(
                      { length: Math.floor((150 + span) / 6) },
                      (_, j) => {
                        const x = 3 + j * 6,
                          dx = side ? 300 - x : x;
                        const h =
                          (6 +
                            21 *
                              Math.abs(
                                Math.cos(x * 0.14 + side) * Math.sin(x * 0.034),
                              )) *
                          (span > 0
                            ? Math.min(1, (150 + span - x) / (span * 2))
                            : 1);
                        return (
                          <path
                            key={side + "-" + j}
                            d={"M" + dx + " " + (31 - h) + "v" + 2 * h}
                            strokeWidth="3"
                            strokeLinecap="round"
                            stroke={side ? "#9ee6c0" : "#d9bdfe"}
                          />
                        );
                      },
                    );
                  })}
                </svg>
                {effects.mode === "Crossfade" ? (
                  <label>
                    {(effects.fade / 1000).toFixed(2)} s overlap
                    <input
                      aria-label="Crossfade duration"
                      type="range"
                      min={250}
                      max={2000}
                      step={250}
                      value={effects.fade}
                      onChange={(e) => adjust({ fade: Number(e.target.value) })}
                    />
                  </label>
                ) : (
                  <p>
                    {effects.mode === "Gapless"
                      ? "Join adjacent tracks without a pause."
                      : "Play one sample at a time."}
                  </p>
                )}
              </div>
              <h3>Equalizer</h3>
              <div className={styles.libChips}>
                {Object.entries(eqPresets).map(([n, bands]) => (
                  <button
                    key={n}
                    aria-pressed={bands.join() === effects.bands.join()}
                    onClick={() => adjust({ bands })}
                  >
                    {n}
                  </button>
                ))}
              </div>
              {["Bass", "Mids", "Treble"].map((name, i) => (
                <label key={i} className={styles.band}>
                  {name}
                  <span>
                    {effects.bands[i] > 0 ? "+" : ""}
                    {effects.bands[i]} dB
                  </span>
                  <input
                    type="range"
                    aria-label={name}
                    min="-6"
                    max="6"
                    value={effects.bands[i]}
                    onChange={(e) =>
                      adjust({
                        bands: effects.bands.map((v, j) =>
                          i === j ? Number(e.target.value) : v,
                        ),
                      })
                    }
                  />
                </label>
              ))}
            </>
          )}
          {panel === "Timer" && (
            <>
              <h2>Sleep timer</h2>
              <div className={styles.dial}>
                {deadline === -1 ? (
                  <Moon size={48} />
                ) : deadline > 0 ? (
                  time(Math.max(0, Math.ceil((deadline - now) / 1000)))
                ) : (
                  custom + " min"
                )}
              </div>
              {deadline !== 0 ? (
                <>
                  <p>
                    {end
                      ? "Playback will stop at the end of this track."
                      : "Playback will pause when the countdown ends."}
                  </p>
                  {deadline > 0 && (
                    <button
                      className={styles.libPrimary}
                      onClick={() => sleep(deadline + 300000)}
                    >
                      Add 5 minutes
                    </button>
                  )}
                  <button className={styles.libAction} onClick={() => sleep(0)}>
                    Cancel timer
                  </button>
                </>
              ) : (
                <>
                  <p>Choose a duration</p>
                  <div className={styles.libChips}>
                    {[5, 10, 15, 30, 45, 60].map((n) => (
                      <button
                        key={n}
                        aria-pressed={custom === n}
                        onClick={() => minutes(n)}
                      >
                        {n}
                      </button>
                    ))}
                  </div>
                  <input
                    aria-label="Custom minutes"
                    type="range"
                    min={1}
                    max={120}
                    value={custom}
                    onChange={(e) => minutes(Number(e.target.value))}
                  />
                  <button
                    className={styles.libPrimary}
                    onClick={() => {
                      tick(Date.now());
                      sleep(Date.now() + custom * 60000);
                    }}
                  >
                    Start timer
                  </button>
                  <button
                    className={styles.libAction}
                    onClick={() => sleep(-1)}
                  >
                    <Moon size={20} />
                    End of track
                  </button>
                </>
              )}
            </>
          )}
          {panel === "Stats" && (
            <>
              <h2>Listening stats</h2>
              <div className={styles.libChips}>
                <button aria-pressed={weekly} onClick={() => setWeekly(true)}>
                  Last 7 days
                </button>
                <button aria-pressed={!weekly} onClick={() => setWeekly(false)}>
                  Last 200 plays
                </button>
              </div>
              <div className={styles.chart}>
                <h2>
                  {total} {total === 1 ? "play" : "plays"}
                </h2>
                {weekly && (
                  <div>
                    {daily.map((n, i) => (
                      <span key={i}>
                        {n || ""}
                        <i
                          style={{
                            height: 5 + (n * 76) / Math.max(1, ...daily),
                          }}
                        />
                        {
                          ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][
                            (new Date().getDay() + i) % 7
                          ]
                        }
                      </span>
                    ))}
                  </div>
                )}
              </div>
              {!total ? (
                <p>Play a sample to start your chart.</p>
              ) : (
                <>
                  <h3>Top tracks</h3>
                  {ranking.map(([id, n]) => (
                    <button
                      key={id}
                      className={styles.libRow}
                      onClick={() => replay(id)}
                    >
                      <img
                        src={media[id].cover}
                        width={48}
                        height={48}
                        alt=""
                      />
                      <span>
                        <b>{samples[id].title}</b>
                        <small>{samples[id].artist}</small>
                      </span>
                      {n}×
                    </button>
                  ))}
                </>
              )}
              <p>Based on up to 200 recent sample starts in this browser.</p>
            </>
          )}
        </div>
        <button className={styles.dock} onClick={toggle}>
          {playing ? <Pause size={17} /> : <Play size={17} />}{" "}
          {playing ? "Pause" : "Play"} · {track.title}
        </button>
      </div>
    );
  }

  function can(d: number) {
    return (
      (index + d >= 0 && index + d < list.length) ||
      (repeat === 1 && list.length > 1)
    );
  }
  function move(d: number, ended = false) {
    if (ended) {
      active.current = null;
      if (end) {
        stopAudio();
        setTime(0);
        setDeadline(0);
        return;
      }
    }
    if (ended && (repeat === 2 || (repeat === 1 && list.length === 1)))
      return play(current);
    if (can(d)) return play(list[(index + d + list.length) % list.length]);
    if (ended) {
      stopAudio();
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
  function pick(id: number, inDaily = false) {
    const s = samples[id],
      liked = saved.includes(id);
    const hint = liked
      ? "In your library"
      : recent.includes(id)
        ? "Played recently"
        : "New for you";
    return (
      <div
        key={id}
        className={styles.item}
        data-active={id === current && playing}
      >
        <button
          className={styles.select}
          onClick={() => (inDaily ? beginMix(id) : replay(id))}
        >
          <img alt="" src={media[id].cover} />
          <span>
            <b>{s.title}</b>
            <small>
              {s.artist}
              {!showHidden && " · " + hint}
            </small>
          </span>
        </button>
        {!showHidden && (
          <button
            aria-label={(liked ? "Unsave " : "Save ") + s.title}
            aria-pressed={liked}
            className={styles.icon}
            onClick={() => save(id)}
          >
            {liked ? (
              <CheckCircle2 color="#1ed760" size={21} />
            ) : (
              <CirclePlus size={21} />
            )}
          </button>
        )}
        <button
          aria-label={(showHidden ? "Restore " : "Hide ") + s.title}
          className={styles.icon}
          onClick={() => feedback(id)}
        >
          {showHidden ? <Undo2 size={21} /> : <CircleMinus size={20} />}
        </button>
      </div>
    );
  }

  function searchPanel() {
    const query = norm(term);
    const match = (s: string) =>
      query.split(" ").every((word) => norm(s).includes(word));
    const score = (s: string) =>
      norm(s) === query
        ? 0
        : norm(s).startsWith(query)
          ? 1
          : norm(s).includes(query)
            ? 2
            : 3;
    const rank = (i: number) =>
      (saved.includes(i) ? 40 : 0) +
      (recent.includes(i) ? 32 - 3 * recent.indexOf(i) : 0);
    const hits = collections[2].ids
      .filter((i) =>
        match([samples[i].title, samples[i].artist, genres[i]].join(" ")),
      )
      .sort(
        (a, b) =>
          score(samples[a].title) - score(samples[b].title) ||
          rank(b) - rank(a),
      );
    const artists = hits.filter((i) => match(samples[i].artist));
    const albums = hits.filter((i) =>
      match(samples[i].title + " " + samples[i].artist),
    );
    const lists = shelf.lists
      .map((p) => ({ name: p.name, ids: resolveList(p, session, shelf) }))
      .filter((c) => c.ids.length > 0 && match(c.name));
    const sections: [string, number][] = [
      ["All", hits.length + artists.length + lists.length],
      ["Tracks", hits.length],
      ["Artists", artists.length],
      ["Albums", albums.length],
      ["Playlists", lists.length],
    ];
    const visible = (s: string) => filter === "All" || filter === s;
    const suggestions = [
      ...new Set([
        ...memory.terms,
        ...artists.map((i) => samples[i].artist),
        ...hits.flatMap((i) => [samples[i].title, genres[i]]),
        ...lists.map((l) => l.name),
      ]),
    ]
      .filter((t) => norm(t) !== query && norm(t).includes(query))
      .sort((a, b) => score(a) - score(b))
      .slice(0, 5);
    const chips = (ts: string[]) => (
      <div className={styles.suggestions}>
        {ts.map((t) => (
          <button
            key={t}
            aria-label={"Search for " + t}
            onClick={() => find(t, true)}
          >
            <ArrowUpLeft size={16} />
            {t}
          </button>
        ))}
      </div>
    );
    function row(id: number) {
      const r = samples[id],
        active = playing && id === current,
        liked = saved.includes(id);
      return (
        <div key={id} className={styles.item} data-active={active}>
          <button
            className={styles.select}
            aria-label={(active ? "Pause " : "Play ") + r.title}
            onClick={() => {
              record(term);
              box.current?.blur();
              if (group) startGroup(group, id);
              else replay(id);
            }}
          >
            <img alt="" src={media[id].cover} />
            <span>
              <b>{r.title}</b>
              <small>
                {r.artist} · {genres[id]}
              </small>
            </span>
          </button>
          <button
            className={styles.icon}
            aria-label={(liked ? "Unsave " : "Save ") + r.title}
            onClick={() => save(id)}
          >
            {liked ? (
              <CheckCircle2 color="#1ed760" size={21} />
            ) : (
              <CirclePlus size={21} />
            )}
          </button>
          <button
            aria-label={"Options for " + r.title}
            className={styles.icon}
            onClick={(e) => {
              opener.current = e.currentTarget;
              setMenu(id);
            }}
          >
            <MoreHorizontal size={22} />
          </button>
        </div>
      );
    }
    function collectionCard(label: string, title: string, ids: number[]) {
      return (
        <button
          key={label + title}
          className={styles.resultCard}
          aria-label={label + " " + title}
          onClick={() => explore({ name: title, ids })}
        >
          <img
            style={{ borderRadius: label === "Artist" ? "50%" : "5px" }}
            alt=""
            src={media[ids[0]].cover}
          />
          <span>
            <strong>{title}</strong>
            <small>
              {label} · {ids.length} {ids.length === 1 ? "track" : "tracks"}
            </small>
          </span>
          <ArrowUpRight size={19} />
        </button>
      );
    }
    const moodGrid = (tags: typeof moods) => (
      <div className={styles.moods}>
        {tags.map((m) => (
          <button
            key={m.name}
            style={{ backgroundColor: m.tint }}
            onClick={() => explore(m)}
          >
            <img alt="" src={media[m.ids[0]].cover} />
            <span>{m.name}</span>
          </button>
        ))}
      </div>
    );
    return (
      <>
        <div className={styles.inputRow}>
          <form
            onSubmit={(e) => {
              e.preventDefault();
              find(term, true);
            }}
          >
            <Search size={19} />
            <input
              ref={box}
              type="text"
              maxLength={120}
              aria-label="Search music"
              placeholder="Artists, songs, playlists"
              value={term}
              onChange={(e) => find(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Escape") find("");
              }}
            />
            {term && (
              <button
                aria-label="Clear search"
                type="button"
                onClick={() => {
                  find("");
                  box.current?.focus();
                }}
              >
                <XCircle size={18} />
              </button>
            )}
          </form>
          <button
            aria-label="Recent searches"
            aria-pressed={historyOpen}
            onClick={() => {
              showHistory(!historyOpen);
              confirmClear(false);
            }}
          >
            <History size={22} />
          </button>
        </div>
        <div
          className={styles.scroller}
          key={[term, filter, group?.name, historyOpen].join("|")}
        >
          {historyOpen ? (
            <>
              <div className={styles.sectionTitle}>
                <h2>Recent searches</h2>
                <button onClick={() => showHistory(false)}>Done</button>
              </div>
              <label className={styles.pauseHistory}>
                <input
                  type="checkbox"
                  checked={memory.paused}
                  onChange={(e) =>
                    remember({ ...memory, paused: e.target.checked })
                  }
                />
                Pause search history
              </label>
              {memory.terms.map((t) => (
                <div key={t} className={styles.termRow}>
                  <button onClick={() => find(t, true)}>
                    <History size={17} />
                    <span>{t}</span>
                  </button>
                  <button
                    aria-label={"Remove " + t}
                    onClick={() =>
                      remember({
                        ...memory,
                        terms: memory.terms.filter((x) => x !== t),
                      })
                    }
                  >
                    <X size={17} />
                  </button>
                </div>
              ))}
              {!memory.terms.length ? (
                <p>No recent searches</p>
              ) : clearOpen ? (
                <div className={styles.sectionTitle}>
                  <button onClick={() => confirmClear(false)}>Cancel</button>
                  <button
                    onClick={() => {
                      remember({ ...memory, terms: [] });
                      confirmClear(false);
                    }}
                  >
                    Clear all
                  </button>
                </div>
              ) : (
                <button
                  className={styles.erase}
                  onClick={() => confirmClear(true)}
                >
                  Clear recent searches
                </button>
              )}
            </>
          ) : group ? (
            <>
              <div className={styles.sectionTitle}>
                <h2>{group.name}</h2>
                <button onClick={() => chooseGroup(null)}>Back</button>
              </div>
              <button
                className={styles.daily}
                style={{ backgroundColor: samples[group.ids[0]].tint + "88" }}
                onClick={() =>
                  startGroup(
                    group,
                    name === group.name && group.ids.includes(current)
                      ? current
                      : group.ids[0],
                  )
                }
                aria-label={
                  (playing && name === group.name
                    ? "Pause collection "
                    : "Play collection ") + group.name
                }
              >
                <img alt="" src={media[group.ids[0]].cover} />
                <span>
                  <strong>{group.name}</strong>
                  <small>
                    {group.ids.length}{" "}
                    {group.ids.length === 1 ? "track" : "tracks"}
                  </small>
                </span>
                <i>
                  {playing && name === group.name ? (
                    <Pause fill="currentColor" />
                  ) : (
                    <Play fill="currentColor" />
                  )}
                </i>
              </button>
              {group.ids.map(row)}
            </>
          ) : !query ? (
            <>
              {home.length > 0 && (
                <>
                  <h2>Suggested searches</h2>
                  {chips(home.slice(0, 5).map((i) => samples[i].artist))}
                </>
              )}
              <h2>Browse by mood</h2>
              {moodGrid(moods)}
              <h2>Browse genres</h2>
              <div className={styles.genres}>
                {genres.map((g, i) => (
                  <button
                    key={g}
                    onClick={() => find(g, true)}
                    style={{ backgroundColor: samples[i].tint + "88" }}
                  >
                    {g}
                    <img alt="" src={media[i].cover} />
                  </button>
                ))}
              </div>
              <h2>Playlists</h2>
              {collections
                .slice(0, 2)
                .map((c) => collectionCard("Playlist", c.name, c.ids))}
            </>
          ) : (
            <>
              <div className={styles.suggestions}>
                {sections
                  .filter(([, n]) => n > 0)
                  .map(([key, n]) => (
                    <button
                      key={key}
                      aria-pressed={filter === key}
                      onClick={() => setFilter(key)}
                    >
                      {key} ({n})
                    </button>
                  ))}
              </div>
              {filter === "All" && suggestions.length > 0 && chips(suggestions)}
              {sections[0][1] === 0 && (
                <p>No matches. Try an artist, playlist or genre.</p>
              )}
              {visible("Artists") && artists.length > 0 && (
                <>
                  <h2>Artists</h2>
                  {artists.map((i) =>
                    collectionCard("Artist", samples[i].artist, [i]),
                  )}
                </>
              )}
              {visible("Tracks") && hits.length > 0 && (
                <>
                  <h2>
                    {filter === "All" && hits.length === 1
                      ? "Top result"
                      : "Tracks"}
                  </h2>
                  {hits.map(row)}
                </>
              )}
              {filter === "Albums" && (
                <>
                  <h2>Albums</h2>
                  {albums.map((i) =>
                    collectionCard("Single", samples[i].title, [i]),
                  )}
                </>
              )}
              {visible("Playlists") && lists.length > 0 && (
                <>
                  <h2>Playlists</h2>
                  {lists.map((c) => collectionCard("Playlist", c.name, c.ids))}
                </>
              )}
              {filter === "All" && hits.length === 1 && (
                <>
                  <h2>Moods for this track</h2>
                  {moodGrid(moods.filter((m) => m.ids.includes(hits[0])))}
                </>
              )}
            </>
          )}
        </div>
      </>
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
      <title>Sidewave · Now Playing</title>
      <audio
        ref={audio}
        onPlaying={(e) => {
          const id = media.findIndex(
            (m) => m.audio === e.currentTarget.currentSrc,
          );
          if (id >= 0 && !mixed.current && !loading.current) logPlay(id);
        }}
        onPlay={() => {
          if (!mixed.current && !loading.current) setPlaying(true);
        }}
        onPause={() => {
          if (!mixed.current && !loading.current) setPlaying(false);
        }}
        onTimeUpdate={(e) => {
          if (!mixed.current && !loading.current && !e.currentTarget.paused)
            setTime(e.currentTarget.currentTime);
        }}
        onEnded={() => {
          if (!mixed.current && !loading.current) move(1, true);
        }}
      />
      <header className={styles.header}>
        <div>
          <AudioLines size={28} strokeWidth={2.7} />
          Sidewave<span>Now Playing</span>
        </div>
        {location.protocol !== "file:" &&
          !location.pathname.endsWith("/floot/player.html") && (
            <a href="/__dev/phase15">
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
                if (deck.current && mixed.current)
                  void deck.current.command(
                    "rate",
                    JSON.stringify({ speed: n }),
                  );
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
              aria-label="Open discovery and queue"
              onClick={() => {
                open("");
                setBrowse(false);
                setLibrary(false);
                setSearching(true);
                setForYou(false);
                setQueue(true);
                requestAnimationFrame(() =>
                  document.getElementById("search-tab")?.focus(),
                );
              }}
            >
              <ListMusic size={24} />
            </button>
          </div>
          <div
            className={styles.disc}
            data-playing={playing}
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
              seek(Number(e.target.value));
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
          <div className={styles.shortcut}>
            <button aria-label="Lyrics" onClick={() => tool("Lyrics")}>
              <Mic2 size={21} />
              <span>Lyrics</span>
            </button>
            <button aria-label="Sound settings" onClick={() => tool("Sound")}>
              <SlidersHorizontal size={21} />
              <span>Sound</span>
            </button>
            <button
              aria-label="Sleep timer"
              data-active={deadline !== 0}
              onClick={() => tool("Timer")}
            >
              <Moon size={21} />
              <span>Timer</span>
            </button>
            <button aria-label="Listening stats" onClick={() => tool("Stats")}>
              <ChartColumn size={21} />
              <span>Stats</span>
            </button>
          </div>
        </section>
        <aside className={styles.side} aria-label="Your music">
          {panel ? (
            controls()
          ) : (
            <>
              <div className={styles.switch}>
                <button
                  aria-pressed={library}
                  onClick={() => {
                    setLibrary(true);
                    setSearching(false);
                    setForYou(false);
                  }}
                >
                  Library
                </button>
                <button
                  id="search-tab"
                  aria-pressed={searching}
                  onClick={() => {
                    setLibrary(false);
                    setSearching(true);
                    setForYou(false);
                    if (searching) find("");
                  }}
                >
                  Search
                </button>
                <button
                  id="recommendations"
                  aria-pressed={forYou}
                  onClick={() => {
                    setLibrary(false);
                    setSearching(false);
                    setForYou(true);
                    setHidden(false);
                  }}
                >
                  For you
                </button>
                <button
                  id="queue-heading"
                  aria-pressed={!library && !searching && !forYou && !browse}
                  onClick={() => {
                    setLibrary(false);
                    setSearching(false);
                    setForYou(false);
                    setBrowse(false);
                  }}
                >
                  Queue
                </button>
                <button
                  aria-pressed={!library && !searching && !forYou && browse}
                  onClick={() => {
                    setLibrary(false);
                    setSearching(false);
                    setForYou(false);
                    setBrowse(true);
                  }}
                >
                  Browse
                </button>
                <button
                  className={styles.collapse}
                  aria-label="Show player"
                  onClick={() => setQueue(false)}
                >
                  <Headphones size={21} />
                </button>
              </div>
              {library ? (
                <LibraryPanel
                  lib={shelf}
                  saveLib={setShelf}
                  media={media}
                  session={session}
                  start={(p, ids, i) =>
                    play(i, {
                      ...session,
                      list: ids,
                      normal: null,
                      name: p.name,
                    })
                  }
                />
              ) : forYou || searching ? (
                <>
                  {searching ? (
                    searchPanel()
                  ) : (
                    <div className={styles.scroller} key={String(showHidden)}>
                      {showHidden ? (
                        <>
                          <div className={styles.sectionTitle}>
                            <h2>Hidden tracks</h2>
                            <button onClick={() => setHidden(false)}>
                              Done
                            </button>
                          </div>
                          {hidden.map((id) => pick(id))}
                          <button
                            className={styles.restore}
                            onClick={() => {
                              setSession((s) => ({ ...s, hidden: [] }));
                              setHidden(false);
                            }}
                          >
                            Restore all
                          </button>
                        </>
                      ) : (
                        <>
                          {recent.length > 0 && (
                            <>
                              <div className={styles.sectionTitle}>
                                <h2>Recently played</h2>
                                {recent.length > 4 && (
                                  <button
                                    onClick={() => setRecent(!showRecent)}
                                  >
                                    {showRecent ? "Show less" : "See all"}
                                  </button>
                                )}
                              </div>
                              <div className={styles.recent}>
                                {recent
                                  .slice(0, showRecent ? recent.length : 4)
                                  .map((id) => (
                                    <button
                                      key={id}
                                      aria-label={
                                        (playing && current === id
                                          ? "Pause "
                                          : "Replay ") + samples[id].title
                                      }
                                      onClick={() => replay(id)}
                                    >
                                      <img alt="" src={media[id].cover} />
                                      <span>{samples[id].title}</span>
                                    </button>
                                  ))}
                              </div>
                            </>
                          )}
                          <div className={styles.sectionTitle}>
                            <h2>Made for you</h2>
                            {hidden.length > 0 && (
                              <button onClick={() => setHidden(true)}>
                                Hidden ({hidden.length})
                              </button>
                            )}
                          </div>
                          {daily.length > 0 ? (
                            <>
                              <button
                                className={styles.daily}
                                style={{
                                  background:
                                    "linear-gradient(110deg," +
                                    samples[daily[0]].tint +
                                    "99,#29282c)",
                                }}
                                aria-label={
                                  activeMix && playing
                                    ? "Pause Daily Mix"
                                    : "Play Daily Mix"
                                }
                                onClick={() =>
                                  beginMix(activeMix ? current : daily[0])
                                }
                              >
                                <img src={media[daily[0]].cover} alt="" />
                                <span>
                                  <strong>Daily Mix</strong>
                                  <small>
                                    {daily.length}{" "}
                                    {daily.length === 1 ? "sample" : "samples"}{" "}
                                    · Updated daily
                                  </small>
                                </span>
                                <i>
                                  {activeMix && playing ? (
                                    <Pause fill="currentColor" />
                                  ) : (
                                    <Play fill="currentColor" />
                                  )}
                                </i>
                              </button>
                              {daily.map((id) => pick(id, true))}
                              {home.length > daily.length && (
                                <>
                                  <h2>Explore more</h2>
                                  {home
                                    .filter((id) => !daily.includes(id))
                                    .map((id) => pick(id))}
                                </>
                              )}
                            </>
                          ) : (
                            <>
                              <p>
                                You’ve hidden all the recommendations. You can
                                still play any track in Browse.
                              </p>
                              <button
                                className={styles.restore}
                                onClick={() =>
                                  setSession((s) => ({ ...s, hidden: [] }))
                                }
                              >
                                Restore all
                              </button>
                            </>
                          )}
                        </>
                      )}
                    </div>
                  )}
                  <div className={styles.mini}>
                    <button
                      onClick={() => setQueue(false)}
                      aria-label="Show Now Playing"
                    >
                      <img src={media[current].cover} alt="" />
                      <span>
                        <b>{track.title}</b>
                        <small>{track.artist}</small>
                      </span>
                    </button>
                    <button
                      aria-label={playing ? "Pause" : "Play"}
                      onClick={toggle}
                    >
                      {playing ? (
                        <Pause fill="currentColor" />
                      ) : (
                        <Play fill="currentColor" />
                      )}
                    </button>
                  </div>
                </>
              ) : (
                <>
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
                      {!collections.some((c) => c.name === name) && (
                        <option disabled value={name}>
                          {name}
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
                </>
              )}{" "}
            </>
          )}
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

// BEGIN AUDIO ENGINE
// Shared by Flutter web and the Floot guest player. All time values are
// milliseconds, except for the sample-frame offsets inside render().
type MixPlan = {
  urls: string[];
  ids: string[];
  fade: number;
  at: number;
  speed: number;
  bands: number[];
};
class SidewaveMixer {
  private ctx = new AudioContext();
  private filters: [BiquadFilterNode, BiquadFilterNode, BiquadFilterNode];
  private trim = this.ctx.createGain();
  private decoded = new Map<string, Promise<AudioBuffer>>();
  private sequence = 0;
  private buffer: AudioBuffer | null = null;
  private source: AudioBufferSourceNode | null = null;
  private offset = 0;
  private began = 0;
  private speed = 1;
  constructor() {
    const filter = (type: BiquadFilterType, hz: number) => {
      const f = this.ctx.createBiquadFilter();
      f.frequency.value = hz;
      f.type = type;
      f.Q.value = 0.8;
      return f;
    };
    this.filters = [
      filter("lowshelf", 180),
      filter("peaking", 1000),
      filter("highshelf", 5000),
    ];
    this.trim
      .connect(this.filters[0])
      .connect(this.filters[1])
      .connect(this.filters[2])
      .connect(this.ctx.destination);
  }
  private decode(url: string) {
    let result = this.decoded.get(url);
    if (!result) {
      result = fetch(url)
        .then((r) => {
          if (!r.ok) throw Error("Sample unavailable");
          return r.arrayBuffer();
        })
        .then((bytes) => this.ctx.decodeAudioData(bytes))
        .catch((e) => {
          this.decoded.delete(url);
          throw e;
        });
      this.decoded.set(url, result);
    }
    return result;
  }
  private render(tracks: AudioBuffer[], fade: number) {
    const rate = this.ctx.sampleRate;
    const starts: number[] = [];
    let frames = 0;
    const overlaps = tracks.map((track, i) => {
      const overlap =
        i === 0
          ? 0
          : Math.floor(
              Math.min(
                (rate * fade) / 1000,
                track.length / 2,
                tracks[i - 1].length / 2,
              ),
            );
      starts.push(frames - overlap);
      frames += track.length - overlap;
      return overlap;
    });
    const mix = this.ctx.createBuffer(1, frames, rate);
    const output = mix.getChannelData(0);
    tracks.forEach((track, i) => {
      const input = track.getChannelData(0),
        start = starts[i],
        overlap = overlaps[i];
      for (let j = 0; j < overlap; j++) {
        const t = j / overlap;
        output[start + j] = output[start + j] * (1 - t) + input[j] * t;
      }
      output.set(input.subarray(overlap), start + overlap);
    });
    this.buffer = mix;
    return tracks.map((track, i) => [
      (starts[i] * 1000) / rate,
      track.duration * 1000,
    ]);
  }
  private run() {
    if (!this.buffer) return;
    this.source?.stop();
    const source = this.ctx.createBufferSource();
    source.buffer = this.buffer;
    source.playbackRate.value = this.speed;
    source.connect(this.trim);
    this.began = this.ctx.currentTime;
    source.start(
      this.began,
      Math.min(this.offset / 1000, this.buffer.duration),
    );
    this.source = source;
  }
  position() {
    return (
      this.offset +
      (this.source
        ? (this.ctx.currentTime - this.began) * 1000 * this.speed
        : 0)
    );
  }
  tone(bands: number[]) {
    const time = this.ctx.currentTime;
    this.trim.gain.setTargetAtTime(
      Math.pow(10, -Math.max(0, ...bands) / 20),
      time,
      0.012,
    );
    this.filters.forEach((f, i) =>
      f.gain.setTargetAtTime(bands[i], time, 0.012),
    );
  }
  stop() {
    ++this.sequence;
    this.source?.stop();
    this.source = null;
    this.buffer = null;
    this.offset = 0;
  }
  async load(data: MixPlan) {
    this.stop();
    const generation = this.sequence;
    await this.ctx.resume();
    const tracks = await Promise.all(data.urls.map((url) => this.decode(url)));
    if (generation !== this.sequence) return [];
    const spans = this.render(tracks, data.fade);
    this.offset = Math.max(0, Math.min(data.at, spans[0][1]));
    this.speed = data.speed;
    this.tone(data.bands);
    this.run();
    return spans;
  }
  async command(method: string, encoded: string) {
    const p = JSON.parse(encoded);
    switch (method) {
      case "load":
        return JSON.stringify(await this.load(p));
      case "read":
        return JSON.stringify(this.position());
      case "tone":
        this.tone(p.bands);
        break;
      case "rate":
        this.offset = this.position();
        this.speed = p.speed;
        this.run();
        break;
      case "stop":
        this.stop();
        break;
      case "close":
        this.stop();
        await this.ctx.close();
        break;
    }
    return "null";
  }
}
