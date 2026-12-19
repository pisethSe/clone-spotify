import { createHash } from "node:crypto";
import { sql } from "kysely";
import { z } from "zod";
import { db } from "../../helpers/db";
import { sharedRequest, SharedFailure as Failure } from "../../helpers/sharedSession";
import { denied, missing, conflicted, visible, type Tx } from "../../helpers/socialStore";
import { maxUpload, renderClip } from "../../helpers/clipMedia";
import { parseRange } from "../../media";

const id = z.number().int().positive().max(2147483647);
const audience = z.enum(["private", "followers", "community"]);
const version = { id, revision: id };
const action = z.discriminatedUnion("action", [
  z
    .object({
      action: z.enum(["save", "publish"]),
      ...version,
      audience,
      title: z.string().trim().min(1).max(60),
      caption: z.string().trim().max(240),
      sticker: z.string().trim().max(28),
      art: z.number().int().min(0).max(7),
      startMs: z.number().int().min(0),
      endMs: id,
    })
    .strict(),
  z.object({ action: z.literal("audience"), ...version, audience }).strict(),
  z.object({ action: z.literal("delete"), ...version }).strict(),
  z
    .object({
      action: z.literal("report"),
      ...version,
      reason: z.enum(["Spam", "Harassment", "Rights concern", "Other"]),
    })
    .strict(),
  z
    .object({
      action: z.literal("moderate"),
      ...version,
      report: id,
      decision: z.enum(["dismiss", "remove"]),
    })
    .strict(),
]);
const number = z.coerce.number().int().positive().max(2147483647);
const query = z
  .object({
    view: z.enum(["mine", "feed", "reports", "detail", "play"]),
    id: number.optional(),
    revision: number.optional(),
    before: number.optional(),
    report: number.optional(),
  })
  .strict();
const bad = () => new Failure(400, "Check the clip details and try again.");
const pageSize = 24;
const fields = sql`c.id,c.owner,c.revision,c.title,c.caption,c.art,c.sticker,c.kind,c.state,c.audience,
 c.duration_ms AS "durationMs",c.draft_start AS "draftStart",c.draft_end AS "draftEnd",
 c.planned_audience AS "plannedAudience",c.updated_at AS "updatedAt",p.name,p.handle`;
const source = sql`sidewave_clips c LEFT JOIN sidewave_profiles p ON p.user_id=c.owner`;
// Shares require an active community profile, mutual visibility and the current follow state.
const shared = (user: number) => sql`(c.state='published' AND p.user_id IS NOT NULL
 AND EXISTS(SELECT 1 FROM sidewave_profiles me WHERE me.user_id=${user})
 AND ${visible(user, sql.ref("c.owner"))}
 AND (c.audience='community' OR (c.audience='followers' AND EXISTS(
 SELECT 1 FROM sidewave_follows f WHERE f.follower=${user} AND f.target=c.owner AND f.accepted))))`;
const reviewer = (user: number) => sql`EXISTS(SELECT 1 FROM users WHERE id=${user} AND role='admin')`;
async function roles(tx: Tx, user: number) {
  return (
    await sql<{ admin: boolean; community: boolean }>`SELECT ${reviewer(user)} AS admin,
   EXISTS(SELECT 1 FROM sidewave_profiles WHERE user_id=${user}) AS community`.execute(tx)
  ).rows[0];
}
function params(req: Request) {
  const search = new URL(req.url).searchParams;
  if (search.size !== new Set(search.keys()).size) throw bad();
  return Object.fromEntries(search);
}
type Asset = { id: number; kind: string; media: Uint8Array; revision: number; durationMs: number };
function stream(req: Request, row: Asset) {
  const range = req.headers.get("range"),
    size = row.media.length;
  const part = range ? parseRange(range, size) : { from: 0, to: size - 1 };
  if (!part) return new Response(null, { status: 416, headers: { "Content-Range": "bytes */" + size } });
  const { from, to } = part;
  return new Response(req.method === "HEAD" ? null : new Uint8Array(row.media.subarray(from, to + 1)), {
    status: range ? 206 : 200,
    headers: {
      "Content-Type": row.kind === "video" ? "video/mp4" : "audio/mpeg",
      "Accept-Ranges": "bytes",
      "Content-Length": String(to - from + 1),
      "X-Content-Type-Options": "nosniff",
      ...(range ? { "Content-Range": "bytes " + from + "-" + to + "/" + size } : {}),
    },
  });
}
export function getClips(req: Request) {
  return sharedRequest(req, async (user) => {
    const parsed = query.safeParse(params(req));
    if (!parsed.success) throw bad();
    const q = parsed.data;
    return db
      .transaction()
      .setIsolationLevel("repeatable read")
      .execute(async (tx) => {
        const flags = await roles(tx, user);
        if (q.view === "play" || q.view === "detail") {
          if (!q.id || (q.view === "play" && !q.revision)) throw bad();
          const review = q.report
            ? sql`(${reviewer(user)} AND EXISTS(SELECT 1 FROM sidewave_clip_reports r
        WHERE r.id=${q.report} AND r.clip=c.id AND r.status='open'))`
            : sql`false`;
          const row = (
            await sql<Asset>`SELECT ${fields} ${q.view === "play" ? sql`,c.media` : sql``} FROM ${source}
        WHERE c.id=${q.id} AND c.media IS NOT NULL AND (c.owner=${user} OR ${shared(user)} OR ${review})`.execute(
              tx,
            )
          ).rows[0];
          if (!row || (q.revision && row.revision !== q.revision)) throw missing();
          return q.view === "play" ? stream(req, row) : { ...flags, clip: row };
        }
        let rows: unknown[];
        if (q.view === "reports") {
          if (!flags.admin) throw denied();
          rows = (
            await sql`SELECT ${fields},r.id AS report,r.reason FROM ${source} JOIN sidewave_clip_reports r ON r.clip=c.id
       WHERE r.status='open' AND c.media IS NOT NULL ${q.before ? sql`AND r.id<${q.before}` : sql``}
       ORDER BY r.id DESC LIMIT ${pageSize + 1}`.execute(tx)
          ).rows;
        } else {
          rows = (
            await sql`SELECT ${fields} FROM ${source} WHERE c.media IS NOT NULL
       AND ${q.view === "mine" ? sql`c.owner=${user}` : sql`c.owner<>${user} AND ${shared(user)}`}
       ${q.before ? sql`AND c.id<${q.before}` : sql``} ORDER BY c.id DESC LIMIT ${pageSize + 1}`.execute(tx)
          ).rows;
        }
        return { ...flags, rows: rows.slice(0, pageSize), more: rows.length > pageSize };
      });
  });
}
async function existing(user: number, nonce: string, hash: string) {
  const row = (
    await sql<{
      id: number;
      fingerprint: string;
      state: string;
    }>`SELECT id,fingerprint,state FROM sidewave_clips
   WHERE owner=${user} AND nonce=${nonce}`.execute(db)
  ).rows[0];
  if (!row) return;
  if (row.fingerprint !== hash || row.state !== "draft") throw conflicted();
  return { id: row.id };
}
export function uploadClip(req: Request) {
  return sharedRequest(req, async (user) => {
    const parsed = z.object({ nonce: z.string().uuid() }).strict().safeParse(params(req));
    if (!parsed.success) throw bad();
    if (req.headers.get("content-type") !== "application/octet-stream")
      throw new Failure(415, "Send a recording.");
    const bytes = new Uint8Array(await req.arrayBuffer());
    if (bytes.length > maxUpload) throw new Failure(413, "Choose a recording up to 24 MB.");
    const nonce = parsed.data.nonce,
      hash = createHash("sha256").update(bytes).digest("hex");
    const found = await existing(user, nonce, hash);
    if (found) return found;
    const media = await renderClip(bytes);
    const result = await db.transaction().execute(async (tx) => {
      await sql`SELECT id FROM users WHERE id=${user} FOR UPDATE`.execute(tx);
      const { count } = (
        await sql<{ count: number }>`SELECT count(*)::int AS count FROM sidewave_clips
     WHERE owner=${user} AND media IS NOT NULL`.execute(tx)
      ).rows[0];
      if (count >= 40) throw new Failure(409, "Your studio holds 40 clips. Delete one to make space.");
      return (
        await sql<{ id: number }>`INSERT INTO sidewave_clips(owner,nonce,fingerprint,kind,duration_ms,media)
    VALUES(${user},${nonce},${hash},${media.kind},${media.ms},${media.bytes})
    ON CONFLICT(owner,nonce) DO NOTHING RETURNING id`.execute(tx)
      ).rows[0];
    });
    if (result) return result;
    const retry = await existing(user, nonce, hash);
    if (!retry) throw conflicted();
    return retry;
  });
}
async function erase(tx: Tx, clip: number, actor: number, reason: "deleted" | "removed") {
  await sql`UPDATE sidewave_clips SET state=${reason},media=NULL,audience='private',title='',caption='',sticker='',
  fingerprint='',draft_start=NULL,draft_end=NULL,planned_audience=NULL,revision=revision+1,updated_at=now() WHERE id=${clip}`.execute(
    tx,
  );
  await sql`UPDATE sidewave_clip_reports SET status=${reason},reviewer=${actor},reviewed_at=now()
  WHERE clip=${clip} AND status='open'`.execute(tx);
}
export function changeClip(req: Request) {
  return sharedRequest(req, async (user) => {
    if (req.headers.get("content-type")?.split(";")[0] !== "application/json") throw bad();
    const payload = action.safeParse(await req.json().catch(() => null));
    if (!payload.success) throw bad();
    const a = payload.data;
    let trimmed: Awaited<ReturnType<typeof renderClip>> | undefined;
    if (a.action === "publish") {
      // Render outside the write transaction. The final commit rechecks ownership and revision.
      const row = (
        await sql<Asset>`SELECT revision,duration_ms AS "durationMs",media FROM sidewave_clips
      WHERE owner=${user} AND id=${a.id} AND media IS NOT NULL`.execute(db)
      ).rows[0];
      if (!row) throw missing();
      if (row.revision !== a.revision) throw conflicted();
      if (a.endMs > row.durationMs || a.endMs - a.startMs < 450) throw bad();
      if (a.startMs !== 0 || a.endMs !== row.durationMs) trimmed = await renderClip(row.media, a);
    }
    return db.transaction().execute(async (tx) => {
      const row = (
        await sql<{
          owner: number;
          revision: number;
          state: string;
          duration: number;
        }>`SELECT owner,revision,state,duration_ms AS duration FROM sidewave_clips
     WHERE id=${a.id} AND media IS NOT NULL FOR UPDATE`.execute(tx)
      ).rows[0];
      if (!row) throw missing();
      if (a.action === "report") {
        if (row.owner === user) throw denied();
        const report = await sql`INSERT INTO sidewave_clip_reports(clip,reporter,reason)
      SELECT c.id,${user},${a.reason} FROM ${source} WHERE c.id=${a.id} AND c.revision=${a.revision}
      AND ${shared(user)} ON CONFLICT DO NOTHING RETURNING id`.execute(tx);
        if (!report.rows.length) {
          const allowed =
            await sql`SELECT 1 FROM ${source} WHERE c.id=${a.id} AND c.revision=${a.revision} AND ${shared(user)}`.execute(
              tx,
            );
          if (!allowed.rows.length) throw missing();
        }
        return { ok: true };
      }
      if (a.action === "moderate") {
        if (!(await roles(tx, user)).admin || row.owner === user) throw denied();
        if (row.revision !== a.revision) throw conflicted();
        const target = await sql`SELECT 1 FROM sidewave_clip_reports WHERE id=${a.report}
      AND clip=${a.id} AND status='open' FOR UPDATE`.execute(tx);
        if (!target.rows.length) throw conflicted();
        if (a.decision === "remove") await erase(tx, a.id, user, "removed");
        else
          await sql`UPDATE sidewave_clip_reports SET status='dismissed',reviewer=${user},reviewed_at=now()
      WHERE id=${a.report}`.execute(tx);
        return { ok: true };
      }
      if (row.owner !== user) throw missing();
      if (row.revision !== a.revision) throw conflicted();
      if (a.action === "delete") {
        await erase(tx, a.id, user, "deleted");
        return { ok: true };
      }
      if (a.audience !== "private" && !(await roles(tx, user)).community)
        throw new Failure(403, "Create a community profile before sharing a clip.");
      if (a.action === "save") {
        if (row.state !== "draft") throw conflicted();
        if (a.endMs > row.duration || a.endMs - a.startMs < 450) throw bad();
        await sql`UPDATE sidewave_clips SET title=${a.title},caption=${a.caption},art=${a.art},sticker=${a.sticker},
      draft_start=${a.startMs},draft_end=${a.endMs},planned_audience=${a.audience},
      revision=revision+1,updated_at=now() WHERE id=${a.id}`.execute(tx);
      } else if (a.action === "publish") {
        if (row.state !== "draft") throw conflicted();
        await sql`UPDATE sidewave_clips SET state='published',draft_start=NULL,draft_end=NULL,planned_audience=NULL,
      title=${a.title},caption=${a.caption},
      art=${a.art},sticker=${a.sticker},audience=${a.audience},revision=revision+1,updated_at=now()
      ${trimmed ? sql`,duration_ms=${trimmed.ms},media=${trimmed.bytes}` : sql``}
      WHERE id=${a.id}`.execute(tx);
      } else {
        if (row.state !== "published") throw conflicted();
        await sql`UPDATE sidewave_clips SET audience=${a.audience},revision=revision+1,updated_at=now()
      WHERE id=${a.id}`.execute(tx);
      }
      return { ok: true, revision: row.revision + 1 };
    });
  });
}
