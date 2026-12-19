import { randomBytes, randomUUID, createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { sql } from "kysely";
import { z } from "zod";
import { db } from "../../helpers/db";
import type { Tx } from "../../helpers/socialStore";
import { sharedRequest, SharedFailure as Failure } from "../../helpers/sharedSession";

const id = z.string().uuid(),
  track = z.string().regex(/^[a-z0-9-]{1,120}$/),
  label = z.string().trim().min(1).max(40);
const device = z.discriminatedUnion("action", [
  z.object({ action: z.literal("check"), id }).strict(),
  z.object({ action: z.enum(["register", "rename"]), id, label }).strict(),
  z.object({ action: z.literal("remove"), id }).strict(),
  z.object({ action: z.literal("alerts"), id, enabled: z.boolean() }).strict(),
  z.object({ action: z.enum(["grant", "forget"]), id, track }).strict(),
]);
async function parse<T>(req: Request, schema: z.ZodType<T>) {
  const body = await req.text();
  if (body.length > 5500) throw new Failure(413, "Request too large.");
  const value = schema.safeParse(
    await Promise.resolve()
      .then(() => JSON.parse(body))
      .catch(() => null),
  );
  if (!value.success) throw new Failure(400, "Check your selection and try again.");
  return value.data;
}
export function devices(req: Request) {
  return sharedRequest(req, async (owner) => {
    const d = await parse(req, device);
    return db.transaction().execute(async (tx) => {
      const key = d.id;
      if (d.action === "register") {
        await sql`SELECT id FROM users WHERE id=${owner} FOR UPDATE`.execute(tx);
        const existing = (await sql`SELECT id FROM sidewave_devices WHERE owner=${owner}`.execute(tx)).rows;
        if (existing.length >= 8 && !existing.some((row) => (row as { id: string }).id === key))
          throw new Failure(409, "Remove a device before adding another.");
        await sql`INSERT INTO sidewave_devices(owner,id,label) VALUES(${owner},${key},${d.label})
      ON CONFLICT(owner,id) DO UPDATE SET seen=now()`.execute(tx);
      }
      const found =
        (await sql`SELECT id FROM sidewave_devices WHERE owner=${owner} AND id=${key} FOR UPDATE`.execute(tx))
          .rows.length > 0;
      if (!found && d.action !== "check") throw new Failure(404, "This device is no longer registered.");
      if (d.action === "check" && found)
        await sql`UPDATE sidewave_devices SET seen=now() WHERE owner=${owner} AND id=${key}`.execute(tx);
      if (d.action === "alerts")
        await sql`UPDATE sidewave_devices SET alerts=${d.enabled} WHERE owner=${owner} AND id=${key}`.execute(
          tx,
        );
      if (d.action === "rename")
        await sql`UPDATE sidewave_devices SET label=${d.label} WHERE owner=${owner} AND id=${key}`.execute(
          tx,
        );
      if (d.action === "remove")
        await sql`DELETE FROM sidewave_devices WHERE owner=${owner} AND id=${key}`.execute(tx);
      if (d.action === "forget")
        await sql`DELETE FROM sidewave_downloads WHERE owner=${owner} AND device=${key} AND track=${d.track}`.execute(
          tx,
        );
      let download;
      if (d.action === "grant") {
        const item = await tx
          .selectFrom("sidewaveTracks")
          .select(["previewPath", "id"])
          .where("id", "=", d.track)
          .where("published", "=", true)
          .executeTakeFirst();
        if (!item || item.previewPath.startsWith("apple:")) throw new Failure(404, "This track is unavailable for download.");
        const audio = await readFile(
          new URL("../../../assets/previews/" + item.id + ".mp3", import.meta.url),
        ).catch(() => null);
        if (!audio?.length) throw new Failure(404, "Audio unavailable.");
        await sql`INSERT INTO sidewave_downloads(owner,device,track,expires)
      VALUES(${owner},${key},${d.track},now()+interval '7 days')
      ON CONFLICT(owner,device,track) DO UPDATE SET expires=excluded.expires`.execute(tx);
        download = {
          path: item.previewPath,
          size: audio.length,
          hash: createHash("sha256").update(audio).digest("hex"),
        };
      }
      const list = (
        await sql`SELECT id,label,alerts,seen FROM sidewave_devices WHERE owner=${owner} ORDER BY seen DESC,id`.execute(
          tx,
        )
      ).rows;
      const grants = (
        await sql`SELECT device,track,expires FROM sidewave_downloads d JOIN sidewave_tracks t ON t.id=d.track
    WHERE owner=${owner} AND t.published AND expires>now()`.execute(tx)
      ).rows;
      return { devices: list, grants, download };
    });
  });
}
const base = { room: id, revision: z.number().int().positive() };
const request = z.discriminatedUnion("action", [
  z.object({action:z.literal("redeem"),message:z.number().int().positive().max(2147483647)}).strict(),
  z.object({ action: z.literal("sync") }).strict(),
  z.object({ action: z.literal("create"), track, upcoming: z.array(track).max(39).optional() }).strict(),
  z
    .object({
      action: z.literal("join"),
      code: z
        .string()
        .trim()
        .toUpperCase()
        .regex(/^[A-F0-9]{10}$/),
    })
    .strict(),
  z.object({ action: z.literal("leave"), room: id }).strict(),
  z.object({ ...base, action: z.enum(["play", "pause", "end"]) }).strict(),
  z.object({ ...base, action: z.literal("seek"), ms: z.number().int().nonnegative() }).strict(),
  z.object({ ...base, action: z.literal("transfer"), listener: z.number().int().positive() }).strict(),
  z
    .object({
      ...base,
      action: z.enum(["select", "delete", "moveNext"]),
      index: z.number().int().nonnegative(),
    })
    .strict(),
  z
    .object({ room: id, action: z.literal("react"), reaction: z.enum(["heart", "fire", "clap", "note"]) })
    .strict(),
  z.object({ room: id, action: z.literal("vote"), entry: id }).strict(),
  z
    .object({
      ...base,
      action: z.literal("invite"),
      name: z.string().trim().min(1).max(60),
      role: z.enum(["editor", "viewer"]),
    })
    .strict(),
  z.object({ room: id, action: z.enum(["accept", "decline"]), offer: id }).strict(),
  z.object({ ...base, action: z.literal("add"), track }).strict(),
]);
type Room = {
  id: string;
  code: string;
  host: number;
  queue: string[];
  entryIds: string[];
  currentIndex: number;
  offsetMs: number;
  anchor: Date;
  playing: boolean;
  revision: number;
};
type Person = {
  id: number;
  name: string;
  seen: Date;
  votes: string[];
  reaction: string | null;
  reactedAt: Date | null;
  offer: string | null;
  offerRole: "viewer" | "editor";
  offerName: string | null;
};
const missing = () => new Failure(404, "This session is unavailable.");
const stale = () => new Failure(409, "The session changed. Review the latest queue and try again.");
const idleMs = 90000;
const hostTimeout = 18000;
const limit = 8;
async function participants(tx: Tx, room: string) {
  return (
    await sql<Person>`SELECT listener AS id,coalesce(p.name,u.display_name) AS name,m.seen,m.votes,m.reaction,m.reacted_at,m.offer,m.offer_role,l.name AS offer_name
   FROM sidewave_participants m JOIN users u ON u.id=m.listener LEFT JOIN sidewave_profiles p ON p.user_id=m.listener
   LEFT JOIN sidewave_shared_playlists l ON l.id=m.offer
   WHERE room=${room} ORDER BY joined,listener`.execute(tx)
  ).rows;
}
// Advance the shared timeline without relying on a host phone to fire a timer.
export function advance(r: Room, durations: number[], now: number) {
  if (!r.playing) return;
  let offset = r.offsetMs + Math.max(0, now - r.anchor.getTime());
  while (offset >= durations[r.currentIndex]) {
    offset -= durations[r.currentIndex];
    r.revision++;
    if (r.currentIndex === r.queue.length - 1) {
      r.playing = false;
      offset = 0;
      break;
    }
    r.currentIndex++;
  }
  r.anchor = new Date(now);
  r.offsetMs = offset;
}
export function rooms(req: Request) {
  return sharedRequest(req, async (user) => {
    const data = await parse(req, request);
    return db.transaction().execute(async (tx) => {
      let now = Date.now();
      await sql`DELETE FROM sidewave_rooms WHERE touched<${new Date(now - idleMs)}`.execute(tx);
      await sql`DELETE FROM sidewave_participants WHERE seen<${new Date(now - idleMs)}`.execute(tx);
      const current = (
        await sql<{ room: string }>`SELECT room FROM sidewave_participants WHERE listener=${user}`.execute(tx)
      ).rows[0]?.room;
      const tracks = await tx
        .selectFrom("sidewaveTracks")
        .select(["id", "durationMs", "previewPath", "title"])
        .where("published", "=", true)
        .execute();
      const catalog = new Map(tracks.map((t) => [t.id, t]));
      if ("track" in data && !catalog.has(data.track))
        throw new Failure(404, "This track is no longer available.");
      let key = current;
      const join=data.action==="join"||data.action==="create"||data.action==="redeem";
      let inviter:number|undefined;
      if (join) {
        if (current) throw new Failure(409, "Leave your current session first.");
        if (data.action === "create") {
          key = randomUUID();
          const queue = [data.track, ...(data.upcoming ?? [])];
          if (queue.some((t) => !catalog.has(t)))
            throw new Failure(404, "Some tracks are no longer available.");
          await sql`INSERT INTO sidewave_rooms(id,code,host,queue) VALUES(${key},${randomBytes(5).toString("hex").toUpperCase()},${user},${JSON.stringify(queue)}::jsonb)`.execute(
            tx,
          );
        } else if(data.action==="redeem"){
          const invitation=(await sql<{room:string,sender:number}>`SELECT attachment->>'id' AS room,sender
            FROM sidewave_messages WHERE id=${data.message} AND recipient=${user} AND attachment->>'type'='party'
              AND sent_at>now()-interval '24 hours' AND NOT EXISTS(SELECT 1 FROM sidewave_blocks
              WHERE (actor=sender AND target=recipient) OR (actor=recipient AND target=sender))`.execute(tx)).rows[0];
          if(!invitation)throw missing();
          key=invitation.room;
          inviter=invitation.sender;
        } else {
          key = (await sql<{ id: string }>`SELECT id FROM sidewave_rooms WHERE code=${data.code}`.execute(tx))
            .rows[0]?.id;
          if (!key) throw missing();
        }
      } else if (!key || ("room" in data && data.room !== key)) {
        if (data.action === "sync") return { room: null };
        throw missing();
      }
      const r = (await sql<Room>`SELECT * FROM sidewave_rooms WHERE id=${key} FOR UPDATE`.execute(tx))
        .rows[0];
      if (!r) throw missing();
      now = Date.now(); // Measure elapsed time after waiting for the room lock.
      if(inviter!==undefined && (r.host!==inviter || !(await sql`SELECT 1 FROM sidewave_participants
        WHERE listener=${inviter} AND room=${key} AND seen>now()-interval '18 seconds'`.execute(tx)).rows.length))throw missing();
      if (join) {
        const others = await participants(tx, key);
        if (others.length >= limit) throw new Failure(409, "This session is full.");
        if (
          (
            await sql`SELECT 1 FROM sidewave_blocks b JOIN sidewave_participants p ON p.room=${key}
       WHERE (actor=${user} AND target=listener) OR (target=${user} AND actor=listener) LIMIT 1`.execute(tx)
          ).rows.length
        )
          throw missing();
        const inserted =
          await sql`INSERT INTO sidewave_participants(listener,room) VALUES(${user},${key}) ON CONFLICT DO NOTHING RETURNING listener`.execute(
            tx,
          );
        if (!inserted.rows.length) throw stale();
      }
      let people = await participants(tx, key);
      if (!people.some((p) => p.id === user)) throw missing();
      const fresh = (p: Person) => now - p.seen.getTime() < hostTimeout;
      if (!people.some((p) => p.id === r.host && fresh(p))) {
        const replacement = people.find((p) => p.id !== r.host && fresh(p))?.id ?? user;
        if (replacement !== r.host) {
          r.host = replacement;
          r.revision++;
        }
      }
      await sql`UPDATE sidewave_participants SET seen=now() WHERE room=${key} AND listener=${user}`.execute(
        tx,
      );
      if (data.action === "leave") {
        await sql`DELETE FROM sidewave_participants WHERE listener=${user} AND room=${key}`.execute(tx);
        people = people.filter((p) => p.id !== user);
        if (r.host === user && people.length) {
          r.host = (people.find(fresh) ?? people[0]).id;
          r.revision++;
        }
      }
      const close = async () => {
        await sql`DELETE FROM sidewave_rooms WHERE id=${key}`.execute(tx);
        return { room: null };
      };
      if (!people.length) return close();
      if (r.entryIds.length !== r.queue.length) r.entryIds = r.queue.map(() => randomUUID());
      if (r.queue.some((t) => !catalog.has(t))) {
        const original = r.queue;
        const index = original.slice(0, r.currentIndex).filter((t) => catalog.has(t)).length;
        r.entryIds = r.entryIds.filter((_, i) => catalog.has(original[i]));
        r.queue = original.filter((t) => catalog.has(t));
        if (!r.queue.length) return close();
        if (!catalog.has(original[r.currentIndex])) {
          r.offsetMs = 0;
          r.anchor = new Date(now);
          r.playing = false;
        }
        r.currentIndex = Math.min(index, r.queue.length - 1);
        r.revision++;
      }
      advance(
        r,
        r.queue.map((id) => catalog.get(id)!.durationMs),
        now,
      );
      // A reaction or vote doesn't invalidate an in-flight host command.
      const me = people.find((p) => p.id === user);
      if (me && data.action === "react") {
        if (me.reactedAt && now - me.reactedAt.getTime() < 600)
          throw new Failure(429, "Wait a moment before reacting again.");
        await sql`UPDATE sidewave_participants SET reaction=${data.reaction},reacted_at=now() WHERE listener=${user} AND room=${key}`.execute(
          tx,
        );
      }
      if (me && data.action === "vote") {
        if (r.entryIds.indexOf(data.entry) <= r.currentIndex) throw stale();
        const votes = new Set(me.votes.filter((v) => r.entryIds.includes(v)));
        if (!votes.delete(data.entry)) votes.add(data.entry);
        await sql`UPDATE sidewave_participants SET votes=${JSON.stringify([...votes])}::jsonb WHERE listener=${user} AND room=${key}`.execute(
          tx,
        );
      }
      if (me && (data.action === "accept" || data.action === "decline")) {
        if (!me.offer || data.offer !== me.offer)
          throw new Failure(409, "This invitation is no longer available.");
        if (data.action === "accept") {
          const playlist = (
            await sql<{
              ownerId: number;
            }>`SELECT owner_id FROM sidewave_shared_playlists WHERE id=${me.offer} FOR UPDATE`.execute(tx)
          ).rows[0];
          if (
            !playlist ||
            (
              await sql`SELECT 1 FROM sidewave_blocks WHERE (actor=${user} AND target=${playlist.ownerId}) OR (actor=${playlist.ownerId} AND target=${user})`.execute(
                tx,
              )
            ).rows.length
          )
            throw stale();
          const joined =
            await sql`INSERT INTO sidewave_playlist_members(playlist_id,user_id,role) VALUES(${me.offer},${user},${me.offerRole}) ON CONFLICT DO NOTHING RETURNING user_id`.execute(
              tx,
            );
          if (joined.rows.length)
            await sql`UPDATE sidewave_shared_playlists SET revision=revision+1,updated_at=now() WHERE id=${me.offer}`.execute(
              tx,
            );
        }
        await sql`UPDATE sidewave_participants SET offer=NULL,offer_role=NULL WHERE listener=${user} AND room=${key}`.execute(
          tx,
        );
      }
      if ("revision" in data) {
        if (r.host !== user && data.action !== "add") throw new Failure(403, "Only the host can do that.");
        if (data.revision !== r.revision) throw stale();
        switch (data.action) {
          case "end":
            return close();
          case "play":
            r.playing = true;
            break;
          case "pause":
            r.playing = false;
            break;
          case "seek":
            if (data.ms >= catalog.get(r.queue[r.currentIndex])!.durationMs) throw stale();
            r.offsetMs = data.ms;
            break;
          case "add":
            if (r.queue.length >= 40) throw new Failure(409, "The queue is full.");
            r.entryIds.push(randomUUID());
            r.queue.push(data.track);
            break;
          case "transfer":
            if (!people.some((p) => p.id === data.listener && fresh(p)))
              throw new Failure(409, "Choose a connected listener.");
            r.host = data.listener;
            break;
          case "select":
            if (data.index >= r.queue.length) throw stale();
            r.currentIndex = data.index;
            r.offsetMs = 0;
            break;
          case "moveNext": {
            const next = r.currentIndex + 1;
            if (data.index <= next || data.index >= r.queue.length) throw stale();
            for (const list of [r.queue, r.entryIds]) list.splice(next, 0, ...list.splice(data.index, 1));
            break;
          }
          case "invite": {
            const recipients = people.filter((p) => p.id !== user && fresh(p));
            if (!recipients.length) throw new Failure(409, "Invite a listener to your session first.");
            if (recipients.some((p) => p.offer))
              throw new Failure(409, "A listener still has an open invitation.");
            const list = (
              await sql<{
                id: string;
              }>`INSERT INTO sidewave_shared_playlists(owner_id,name) VALUES(${user},${data.name}) RETURNING id`.execute(
                tx,
              )
            ).rows[0];
            const tracks = [...new Set(r.queue)];
            await sql`INSERT INTO sidewave_playlist_items(playlist_id,track_id,position) VALUES ${sql.join(tracks.map((t, i) => sql`(${list.id},${t},${i})`))}`.execute(
              tx,
            );
            await sql`UPDATE sidewave_participants SET offer=${list.id},offer_role=${data.role} WHERE room=${key} AND listener IN (${sql.join(recipients.map((p) => p.id))})`.execute(
              tx,
            );
            break;
          }
          case "delete":
            if (data.index === r.currentIndex || data.index >= r.queue.length) throw stale();
            r.queue.splice(data.index, 1);
            r.entryIds.splice(data.index, 1);
            if (data.index < r.currentIndex) r.currentIndex--;
            break;
        }
        r.revision++;
      }
      await sql`UPDATE sidewave_rooms SET host=${r.host},entry_ids=${JSON.stringify(r.entryIds)}::jsonb,queue=${JSON.stringify(r.queue)}::jsonb,
    current_index=${r.currentIndex},offset_ms=${r.offsetMs},playing=${r.playing},anchor=${new Date(now)},
    touched=now(),revision=${r.revision} WHERE id=${key}`.execute(tx);
      if (data.action === "leave") return { room: null };
      const host = r.host === user;
      if (["vote", "react", "accept", "decline", "invite"].includes(data.action))
        people = await participants(tx, key);
      const self = people.find((p) => p.id === user)!;
      return {
        room: {
          id: key,
          host: r.host,
          code: host ? r.code : null,
          revision: r.revision,
          index: r.currentIndex,
          position: r.offsetMs,
          playing: r.playing,
          at: now,
          offer: self.offer ? { id: self.offer, name: self.offerName, role: self.offerRole } : null,
          pending: host ? people.filter((p) => p.offer).length : undefined,
          queue: r.queue.map((id, i) => {
            const entry = r.entryIds[i];
            return {
              ...catalog.get(id),
              entry,
              votes: i > r.currentIndex ? people.filter((p) => p.votes.includes(entry)).length : 0,
              voted: i > r.currentIndex && self.votes.includes(entry),
            };
          }),
          people: people.map((p) => ({
            id: p.id,
            name: p.name,
            online: p.id === user || fresh(p),
            reaction: p.reactedAt && now - p.reactedAt.getTime() < 6500 ? p.reaction : null,
          })),
        },
      };
    });
  });
}
const activityRequest = z.discriminatedUnion("action", [
  z.object({ action: z.literal("get") }).strict(),
  z.object({ action: z.literal("set"), enabled: z.boolean() }).strict(),
]);
export function friendActivity(req: Request) {
  return sharedRequest(req, async (user) => {
    const input = await parse(req, activityRequest);
    return db.transaction().execute(async (tx) => {
      if (input.action === "set") {
        const result = await sql`UPDATE sidewave_profiles SET share_plays_since=CASE WHEN ${input.enabled}
         THEN COALESCE(share_plays_since,now()) ELSE NULL END WHERE user_id=${user} RETURNING user_id`.execute(
          tx,
        );
        if (!result.rows.length) throw new Failure(409, "Set up your community profile first.");
      }
      const mine = (
        await sql<{
          enabled: boolean;
        }>`SELECT share_plays_since IS NOT NULL AS enabled FROM sidewave_profiles WHERE user_id=${user}`.execute(
          tx,
        )
      ).rows[0];
      if (!mine) return { profile: false, enabled: false, activity: [] };
      // Project one public sample per consenting mutual follower. The client's
      // private history, playlist names and room codes never enter the result.
      const activity = (
        await sql`
       SELECT p.name,p.handle,recent.track,recent.title,recent.played_at
       FROM sidewave_follows f JOIN sidewave_follows b ON b.follower=f.target AND b.target=f.follower AND b.accepted
       JOIN sidewave_profiles p ON p.user_id=f.target AND p.share_plays_since IS NOT NULL
       JOIN sidewave_listener_state s ON s.user_id=p.user_id
       CROSS JOIN LATERAL (
         SELECT t.id AS track,t.title,(event->>'playedAt')::timestamptz AS played_at
         FROM jsonb_array_elements(s.data->'plays') event JOIN sidewave_tracks t ON t.id=event->>'releaseId' AND t.published
         WHERE (event->>'playedAt')::timestamptz BETWEEN greatest(p.share_plays_since,now()-interval '24 hours') AND now()
         ORDER BY played_at DESC,t.id LIMIT 1
       ) recent
       WHERE f.follower=${user} AND f.accepted AND NOT EXISTS (SELECT 1 FROM sidewave_blocks x
         WHERE (x.actor=${user} AND x.target=f.target) OR (x.actor=f.target AND x.target=${user}))
       ORDER BY recent.played_at DESC,p.handle LIMIT 50`.execute(tx)
      ).rows;
      return { profile: true, enabled: mine.enabled, activity };
    });
  });
}
