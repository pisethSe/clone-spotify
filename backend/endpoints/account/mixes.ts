import { sql } from "kysely";
import { z } from "zod";
import { db } from "../../helpers/db";
import {
  sharedRequest,
  SharedFailure as Failure,
} from "../../helpers/sharedSession";
import {
  connection,
  conflicted,
  denied,
  follows,
  identity,
  missing,
  person,
  self,
  visible,
  type Tx,
} from "../../helpers/socialStore";

const who = z.number().int().positive().max(2147483647);
const track = z.string().regex(/^[a-z0-9-]{1,120}$/);
const revision = z.number().int().nonnegative().max(2147483647);
const schema = z.discriminatedUnion("action", [
  z
    .object({
      action: z.literal("browse"),
      mode: z.enum(["discover", "following", "liked"]).default("discover"),
      query: z.string().trim().max(60).default(""),
      offset: z.number().int().min(0).max(100000).default(0),
    })
    .strict(),
  z.object({ action: z.literal("detail"), who }).strict(),
  z
    .object({
      action: z.literal("publish"),
      profileRevision: who,
      title: z.string().trim().min(1).max(60),
      tracks: z
        .array(track)
        .min(1)
        .max(12)
        .refine((x) => new Set(x).size === x.length),
      revision,
    })
    .strict(),
  z.object({ action: z.literal("unpublish"), revision }).strict(),
  z
    .object({ action: z.literal("heart"), who, revision, liked: z.boolean() })
    .strict(),
  z.object({ action: z.literal("inbox") }).strict(),
  z
    .object({ action: z.literal("friends"), playlist: z.string().uuid() })
    .strict(),
  z
    .object({
      action: z.literal("invite"),
      playlist: z.string().uuid(),
      who,
      role: z.enum(["editor", "viewer"]),
    })
    .strict(),
  z
    .object({
      action: z.literal("respond"),
      id: z.string().uuid(),
      decision: z.enum(["accept", "decline", "cancel"]),
    })
    .strict(),
]);
type Input = z.infer<typeof schema>;
type Mix = { id: number; title: string; tracks: string[]; revision: number };
const expired = () =>
  new Failure(410, "This invitation has expired or was withdrawn.");
const pending = (user: number) =>
  sql`(SELECT count(*)::int FROM sidewave_friend_invites WHERE recipient=${user} AND expires>now())`;

// Neither the viewer’s library nor their play history is used as a public signal.
async function readMixes(
  tx: Tx,
  user: number,
  q: Extract<Input, { action: "browse" | "detail" }>,
) {
  const mode = q.action === "browse" ? q.mode : "detail";
  const liked = sql`EXISTS(SELECT 1 FROM sidewave_mix_hearts h WHERE h.actor=${user} AND h.listener=p.user_id)`;
  const filter =
    q.action === "detail"
      ? sql`p.user_id=${q.who} AND (p.user_id=${user} OR f.accepted OR (p.listed AND NOT p.private))`
      : sql`p.user_id<>${user} AND ${mode === "discover" ? sql`p.listed AND NOT p.private` : mode === "following" ? sql`f.accepted` : sql`${liked} AND (f.accepted OR (p.listed AND NOT p.private))`}
     AND strpos(lower(p.handle||' '||p.name||' '||m.title),lower(${q.query.replace(/^@/, "")}))>0`;
  return (
    await sql<Mix>`
  SELECT ${identity},p.bio,p.private,${connection},m.title,s.tracks,m.updated_at,m.revision,
    ${liked} AS liked,
    (SELECT count(*)::int FROM sidewave_mix_hearts h WHERE h.listener=p.user_id AND ${visible(user, sql.ref("h.actor"))}) AS hearts,
    ARRAY(SELECT t FROM unnest(s.tracks) t WHERE t=ANY(mine.tracks)) AS common
  FROM sidewave_listener_mixes m JOIN sidewave_profiles p ON p.user_id=m.listener
  LEFT JOIN sidewave_listener_mixes mine ON mine.listener=${user}
  ${follows(user)}
  CROSS JOIN LATERAL (SELECT ARRAY(SELECT v FROM unnest(m.tracks) WITH ORDINALITY picks(v,n)
     JOIN sidewave_tracks t ON t.id=v AND t.published ORDER BY n) AS tracks) s
  WHERE ${visible(user, sql.ref("p.user_id"))} AND ${filter} AND (cardinality(s.tracks)>0 OR p.user_id=${user})
  ORDER BY cardinality(ARRAY(SELECT t FROM unnest(s.tracks) t WHERE t=ANY(mine.tracks))) DESC,m.updated_at DESC,p.user_id
  LIMIT 21 OFFSET ${q.action === "browse" ? q.offset : 0}`.execute(tx)
  ).rows;
}

async function lockPair(tx: Tx, user: number, other: number) {
  if (user === other) throw denied();
  const locked =
    await sql`SELECT user_id FROM sidewave_profiles WHERE user_id IN (${user},${other}) ORDER BY user_id FOR UPDATE`.execute(
      tx,
    );
  if (locked.rows.length !== 2) throw missing();
}
async function requireFriend(tx: Tx, user: number, other: number) {
  const target = await person(tx, user, other);
  if (
    !target.canMessage ||
    !target.followsYou ||
    target.relation !== "following"
  )
    throw denied();
}

async function run(tx: Tx, user: number, q: Input) {
  const me = await self(tx, user);
  if (!me) {
    if (
      q.action === "browse" ||
      q.action === "inbox" ||
      q.action === "friends" ||
      q.action === "detail"
    )
      return { me: null };
    throw denied();
  }
  switch (q.action) {
    case "browse": {
      const results = await readMixes(tx, user, q);
      const mine =
        (await readMixes(tx, user, { action: "detail", who: user }))[0] ?? null;
      const summary = (
        await sql<{
          pending: number;
        }>`SELECT ${pending(user)} AS pending`.execute(tx)
      ).rows[0];
      return {
        me,
        mine,
        ...summary,
        mixes: results.slice(0, 20),
        more: results.length > 20,
      };
    }
    case "detail": {
      const mix = (await readMixes(tx, user, q))[0];
      if (!mix) throw missing();
      return { me, mix, profile: await person(tx, user, q.who) };
    }
    case "publish": {
      // Bind publication to the audience shown when the editor was opened.
      const profile =
        await sql`SELECT user_id FROM sidewave_profiles WHERE user_id=${user} AND revision=${q.profileRevision} FOR SHARE`.execute(
          tx,
        );
      if (!profile.rows.length)
        throw new Failure(
          409,
          "Profile settings changed. Reload the editor and check who can see your mix.",
        );
      const tracks = (
        await sql`SELECT id FROM sidewave_tracks WHERE published AND id IN (${sql.join(q.tracks)}) FOR SHARE`.execute(
          tx,
        )
      ).rows;
      if (tracks.length !== q.tracks.length)
        throw new Failure(422, "Choose available tracks only.");
      const change =
        q.revision === 0
          ? sql`INSERT INTO sidewave_listener_mixes(listener,title,tracks,revision) VALUES(${user},${q.title},ARRAY[${sql.join(q.tracks)}],nextval('sidewave_mix_version')) ON CONFLICT DO NOTHING`
          : sql`UPDATE sidewave_listener_mixes SET title=${q.title},tracks=ARRAY[${sql.join(q.tracks)}],revision=nextval('sidewave_mix_version'),updated_at=now() WHERE listener=${user} AND revision=${q.revision}`;
      const saved = (
        await sql<{ revision: number }>`${change} RETURNING revision`.execute(
          tx,
        )
      ).rows[0];
      if (!saved) throw conflicted();
      return saved;
    }
    case "unpublish": {
      const removed =
        await sql`DELETE FROM sidewave_listener_mixes WHERE listener=${user} AND revision=${q.revision} RETURNING listener`.execute(
          tx,
        );
      if (!removed.rows.length) throw conflicted();
      return { ok: true };
    }
    case "heart": {
      await lockPair(tx, user, q.who);
      const mix = (
        await readMixes(tx, user, { action: "detail", who: q.who })
      )[0];
      if (!mix) throw missing();
      const match =
        await sql`SELECT revision FROM sidewave_listener_mixes WHERE listener=${q.who} AND revision=${q.revision} FOR SHARE`.execute(
          tx,
        );
      if (!match.rows.length) throw conflicted();
      if (q.liked)
        await sql`INSERT INTO sidewave_mix_hearts(actor,listener) VALUES(${user},${q.who}) ON CONFLICT DO NOTHING`.execute(
          tx,
        );
      else
        await sql`DELETE FROM sidewave_mix_hearts WHERE actor=${user} AND listener=${q.who}`.execute(
          tx,
        );
      return { ok: true };
    }
    case "friends": {
      const own =
        await sql`SELECT id FROM sidewave_shared_playlists WHERE id=${q.playlist} AND owner_id=${user}`.execute(
          tx,
        );
      if (!own.rows.length) throw missing();
      const friends = (
        await sql`SELECT ${identity},i.id AS invitation,i.role
      FROM sidewave_profiles p ${follows(user)}
      LEFT JOIN sidewave_friend_invites i ON i.recipient=p.user_id AND i.playlist=${q.playlist} AND i.expires>now()
      WHERE f.accepted AND g.accepted AND p.messages<>'none' AND ${me.messages}<>'none'
        AND ${visible(user, sql.ref("p.user_id"))}
        AND NOT EXISTS (SELECT 1 FROM sidewave_playlist_members WHERE playlist_id=${q.playlist} AND user_id=p.user_id)
      ORDER BY p.handle LIMIT 100`.execute(tx)
      ).rows;
      return { me, friends };
    }
    case "invite": {
      await lockPair(tx, user, q.who);
      await requireFriend(tx, user, q.who);
      const owned =
        await sql`SELECT id FROM sidewave_shared_playlists WHERE id=${q.playlist} AND owner_id=${user} FOR UPDATE`.execute(
          tx,
        );
      if (!owned.rows.length) throw missing();
      await sql`DELETE FROM sidewave_friend_invites WHERE sender=${user} AND expires<=now()`.execute(
        tx,
      );
      const inserted =
        await sql`INSERT INTO sidewave_friend_invites(playlist,sender,recipient,role)
       SELECT ${q.playlist},${user},${q.who},${q.role}
       WHERE NOT EXISTS(SELECT 1 FROM sidewave_playlist_members WHERE user_id=${q.who} AND playlist_id=${q.playlist})
       AND (SELECT count(*) FROM sidewave_friend_invites WHERE sender=${user})<50
       ON CONFLICT DO NOTHING RETURNING id,expires`.execute(tx);
      if (!inserted.rows.length)
        throw new Failure(
          409,
          "This friend already has access or an invitation, or the invitation limit was reached.",
        );
      return inserted.rows[0];
    }
    case "inbox": {
      const invites = (
        await sql`SELECT i.id,i.role,i.expires,i.sender=${user} AS sent,sp.name AS title,p.name,p.handle,p.user_id AS peer
       FROM sidewave_friend_invites i JOIN sidewave_shared_playlists sp ON sp.id=i.playlist AND sp.owner_id=i.sender
       JOIN sidewave_profiles p ON p.user_id=CASE WHEN i.sender=${user} THEN i.recipient ELSE i.sender END
       ${follows(user)}
       WHERE (i.sender=${user} OR i.recipient=${user}) AND i.expires>now() AND f.accepted AND g.accepted AND ${visible(user, sql.ref("p.user_id"))}
       ORDER BY i.expires DESC`.execute(tx)
      ).rows;
      return { me, invites };
    }
    case "respond": {
      const invite = (
        await sql<{
          sender: number;
          recipient: number;
          playlist: string;
          role: string;
        }>`
       SELECT sender,recipient,playlist,role FROM sidewave_friend_invites WHERE id=${q.id} AND expires>now()
        AND ${q.decision === "cancel" ? sql`sender` : sql`recipient`}=${user}`.execute(
          tx,
        )
      ).rows[0];
      if (!invite) throw expired();
      if (q.decision === "accept") {
        await lockPair(tx, user, invite.sender);
        await requireFriend(tx, user, invite.sender);
        const available =
          await sql`SELECT id FROM sidewave_shared_playlists WHERE id=${invite.playlist} AND owner_id=${invite.sender} FOR UPDATE`.execute(
            tx,
          );
        if (!available.rows.length) throw expired();
      }
      const deleted =
        await sql`DELETE FROM sidewave_friend_invites WHERE id=${q.id} AND expires>clock_timestamp() RETURNING id`.execute(
          tx,
        );
      if (!deleted.rows.length) throw expired();
      if (q.decision !== "accept") return { ok: true };
      const joined =
        await sql`INSERT INTO sidewave_playlist_members(playlist_id,user_id,role)
      VALUES(${invite.playlist},${user},${invite.role}) ON CONFLICT DO NOTHING RETURNING user_id`.execute(
          tx,
        );
      if (!joined.rows.length) throw conflicted();
      await sql`UPDATE sidewave_shared_playlists SET revision=revision+1,updated_at=now() WHERE id=${invite.playlist}`.execute(
        tx,
      );
      return { playlist: invite.playlist };
    }
  }
}
export function listenerMixes(request: Request) {
  return sharedRequest(request, async (user) => {
    if (
      request.headers
        .get("content-type")
        ?.split(";")[0]
        .trim()
        .toLowerCase() !== "application/json"
    )
      throw new Failure(415, "Expected JSON.");
    const body = await request.text();
    if (body.length > 5000) throw new Failure(413, "Mix request too large.");
    const parsed = schema.safeParse(
      await Promise.resolve()
        .then(() => JSON.parse(body))
        .catch(() => null),
    );
    if (!parsed.success) throw new Failure(400, "Invalid mix request.");
    return db.transaction().execute((tx) => run(tx, user, parsed.data));
  });
}
