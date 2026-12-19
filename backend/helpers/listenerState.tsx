import { z } from "zod";

const labels = z.array(z.string().min(1).max(120)).max(500);

export const maxPlaylists = 100;
export const maxPlaylistNameLength = 60;

const playlist = z.object({
  id: z.string().regex(/^[a-z0-9-]{1,60}$/),
  name: z.string().trim().min(1).max(maxPlaylistNameLength),
  releaseIds: z.array(z.string().min(1).max(120)).max(100)
    .transform(ids => [...new Set(ids)]),
});

export const playlistsSchema = z.array(playlist).max(maxPlaylists).default([])
  .refine(items => new Set(items.map(item => item.id)).size === items.length, "Duplicate playlist IDs");
export type Playlist = z.infer<typeof playlist>;

const mediaId = z.string().regex(/^[a-z0-9-]{1,120}$/);
const moment = z.object({id:mediaId,ms:z.number().int().min(0).max(86400000)}).strict();
const spoken = z.object({
  speed:z.number().refine(n=>[0.75,1,1.25,1.5,1.75,2].includes(n)),
  progress:z.array(moment.extend({done:z.boolean()}).strict()).max(200)
    .refine(items=>new Set(items.map(item=>item.id)).size===items.length),
  marks:z.array(moment).max(100)
    .refine(items=>new Set(items.map(item=>item.id+":"+item.ms)).size===items.length),
  books:z.array(mediaId).max(100).refine(ids=>new Set(ids).size===ids.length),
}).strict();
const uniqueIds = z.array(mediaId).max(500).transform(v=>[...new Set(v)]);

const queueIds = z.array(mediaId).max(500).refine(ids => new Set(ids).size === ids.length);
const queueSettings = z.object({
  source: z.string().regex(/^(?:catalog|manual|(?:playlist|mix|shared):[a-zA-Z0-9_-]{1,120})$/),
  title: z.string().trim().min(1).max(160),
  repeat: z.enum(["off", "all", "one"]),
  original: queueIds.optional(),
}).strict();

const playlistId = playlist.shape.id;
const organizer = z.object({
  sort: z.enum(["newest", "name", "size"]),
  folders: z.array(z.object({ id: playlistId, name: playlist.shape.name }).strict()).max(50),
  items: z.array(z.object({
    id: playlistId,
    folder: playlistId.optional(),
    cover: mediaId.optional(),
    pinned: z.boolean().optional(),
    rule: z.enum(["saved", "recent", "followed"]).optional(),
  }).strict()).max(maxPlaylists),
}).strict().refine(({folders, items}) => {
  const ids = new Set(folders.map(f => f.id));
  return ids.size === folders.length &&
    new Set(items.map(p => p.id)).size === items.length &&
    items.every(p => !p.folder || ids.has(p.folder));
}, "Invalid folder or duplicate organizer entry");

export const listenerState = z.object({
  profile: z.object({
    name: z.string().max(32),
    complete: z.boolean(),
    reduceMotion: z.boolean(),
    artists: labels,
    podcasts: labels,
  }),
  saved: labels,
  playlists: playlistsSchema,
  organizer: organizer.optional(),
  playerPrefs: z.object({
    speed: spoken.shape.speed,
    haptics: z.boolean(),
    expandedQueue: z.boolean(),
  }).strict().optional(),
  queueOrder: queueIds.optional(),
  queueSettings: queueSettings.nullable().optional(),
  playback: z.object({releaseId:mediaId,positionMs:z.number().int().min(0).max(86400000)}).strict().nullable().optional(),
  savedEpisodes: z.array(z.string().regex(/^[a-z0-9-]{1,120}\/[a-z0-9-]{1,120}$/)).max(500)
    .transform(ids=>[...new Set(ids)]).optional(),
  savedEvents: uniqueIds.optional(),
  hiddenRecommendations: uniqueIds.optional(),
  artistPrefs: z.object({
    alerts:z.array(mediaId).max(100).refine(ids=>new Set(ids).size===ids.length),
    read:z.array(mediaId).max(500).refine(ids=>new Set(ids).size===ids.length),
    wishlist:z.record(mediaId,z.enum(["XS","S","M","L","XL","2XL","one"])).refine(items=>Object.keys(items).length<=100),
    contribute:z.boolean()
  }).strict().optional(),
  spoken: spoken.optional(),
  discovery: z.object({
    history: z.boolean(),
    balance: z.enum(["balanced", "familiar", "fresh"]),
    feedback: z.record(mediaId, z.enum(["more","less"]))
      .refine(items=>Object.keys(items).length<=100),
    weekly: z.object({
      week: z.string().date().refine(v=>new Date(v+"T00:00:00Z").getUTCDay()===1),
      ids: z.array(mediaId).min(1).max(5).refine(ids=>new Set(ids).size===ids.length),
    }).strict().nullable(),
  }).strict().optional(),
  searchPaused:z.boolean().optional(),
  sound:z.object({
    mode:z.enum(["standard","gapless","crossfade"]),
    fade:z.number().int().min(250).max(2000),
    bands:z.array(z.number().int().min(-6).max(6)).length(3),
  }).strict().optional(),
  plays:z.array(z.object({
    releaseId:mediaId,
    playedAt:z.string().datetime({offset:true}),
  }).strict()).max(200).refine(plays=>plays.every(p=>Date.parse(p.playedAt)>=0 &&
    Date.parse(p.playedAt)<=Date.now()+300000)).optional(),
  searchActivity: z.object({
    enabled:z.boolean(),
    picks:z.array(z.object({id:mediaId,at:z.string().datetime()}).strict()).max(12),
  }).strict().refine(({enabled,picks}) =>
    (enabled || !picks.length) && new Set(picks.map(p=>p.id)).size === picks.length
    && picks.every(p=>Date.parse(p.at)>=0 && Date.parse(p.at)<=Date.now()+300000)
  ).optional(),
  dailyMix: z.object({
    day: z.string().date(),
    ids: z.array(mediaId).min(1).max(6).refine(ids => new Set(ids).size === ids.length),
  }).strict().nullable().optional(),
  history: z.array(z.object({releaseId:mediaId,playedAt:z.string().datetime({offset:true})})).max(100)
    .refine(items=>new Set(items.map(i=>i.releaseId)).size===items.length).optional(),
  goal: z.number().int().refine(n=>[3,4,5,7,10].includes(n)).optional(),
  ratings: z.record(mediaId,z.number().int().min(1).max(5))
    .refine(values=>Object.keys(values).length<=500).optional(),
}).refine(state => {
  const lists = new Map(state.playlists.map(p => [p.id, p]));
  return state.organizer?.items.every(p => lists.has(p.id) &&
    (!p.rule || lists.get(p.id)?.releaseIds.length === 0)) ?? true;
}, "Invalid personal playlist reference").refine(state => {
  if (!state.queueSettings) return true;
  const order = new Set(state.queueOrder);
  const original = state.queueSettings.original;
  return order.size > 0 && (!original || (original.length === order.size &&
    original.length > 1 && original.every(id => order.has(id))));
}, "Shuffled and original queues must contain the same media");

export type ListenerState = z.infer<typeof listenerState>;
export type ListenerSnapshot = { revision: number; data: ListenerState | null };
