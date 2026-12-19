import { compare } from "bcryptjs";
import { sql } from "kysely";
import { z } from "zod";
import { db } from "../../helpers/db";
import { getServerUserSession } from "../../helpers/getServerUserSession";
import { clearServerSession, NotAuthenticatedError } from "../../helpers/getSetServerSession";

import { addressKey } from "../../helpers/recovery";
import type { Tx } from "../../helpers/socialStore";

const password = z.string().min(1).max(1024);
const actions = z.discriminatedUnion("action", [
  z.object({ action: z.literal("export"), password }).strict(),
  z.object({ action: z.literal("media"), password, id: z.number().int().positive() }).strict(),
  z.object({ action: z.literal("delete"), password, confirmation: z.literal("DELETE") }).strict(),
]);
const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };
const report = (error: string, status: number) => Response.json({ error }, { status, headers });

async function accountData(tx: Tx, id: number) {
  const rows = async (query: ReturnType<typeof sql>) => (await query.execute(tx)).rows;
  // Explicit column lists keep authentication material and internal moderation data out of exports.
  return {
    version: 1,
    exportedAt: new Date().toISOString(),
    account: (
      await rows(sql`SELECT id,email,display_name,avatar_url,created_at FROM users WHERE id=${id}`)
    )[0],
    library:
      (await rows(sql`SELECT data,updated_at FROM sidewave_listener_state WHERE user_id=${id}`))[0] ?? null,
    feedback: await rows(
      sql`SELECT id,category,message,created_at FROM sidewave_feedback WHERE user_id=${id}`,
    ),
    sharedPlaylists:
      await rows(sql`SELECT p.id,p.name,p.updated_at,coalesce(jsonb_agg(i.track_id ORDER BY i.position)
    FILTER(WHERE i.track_id IS NOT NULL),'[]'::jsonb) AS tracks FROM sidewave_shared_playlists p
    LEFT JOIN sidewave_playlist_items i ON i.playlist_id=p.id WHERE p.owner_id=${id} GROUP BY p.id`),
    collaboration: await rows(
      sql`SELECT playlist_id,role FROM sidewave_playlist_members WHERE user_id=${id}`,
    ),
    community:
      (
        await rows(
          sql`SELECT handle,name,bio,private,listed,messages,alerts,muted_categories,share_plays_since FROM sidewave_profiles WHERE user_id=${id}`,
        )
      )[0] ?? null,
    follows: await rows(
      sql`SELECT follower,target,accepted FROM sidewave_follows WHERE follower=${id} OR target=${id}`,
    ),
    featuredMix: await rows(sql`SELECT title,tracks,revision,updated_at FROM sidewave_listener_mixes WHERE listener=${id}`),
    likedMixes: await rows(sql`SELECT listener FROM sidewave_mix_hearts WHERE actor=${id}`),
    friendInvites: await rows(sql`SELECT playlist,sender,recipient,role,expires FROM sidewave_friend_invites WHERE (sender=${id} OR recipient=${id}) AND expires>now()`),
    blocks: await rows(sql`SELECT target FROM sidewave_blocks WHERE actor=${id}`),
    sentMessages: await rows(
      sql`SELECT id,recipient,body,attachment,sent_at FROM sidewave_messages WHERE sender=${id}`,
    ),
    comments: await rows(
      sql`SELECT id,episode,parent,body,sent_at FROM sidewave_comments WHERE author=${id}`,
    ),
    likes: await rows(sql`SELECT comment_id FROM sidewave_likes WHERE actor=${id}`),
    notifications: await rows(
      sql`SELECT kind,ref,episode,sent_at,seen FROM sidewave_alerts WHERE recipient=${id}`,
    ),
    reports: await rows(
      sql`SELECT id,kind,reason,status,sent_at FROM sidewave_reports WHERE reporter=${id}`,
    ),
    clipReports: await rows(
      sql`SELECT id,reason,status,created_at FROM sidewave_clip_reports WHERE reporter=${id}`,
    ),
    clips:
      await rows(sql`SELECT id,title,caption,sticker,art,kind,duration_ms,state,audience,created_at,updated_at,
     draft_start,draft_end,planned_audience,media IS NOT NULL AS available FROM sidewave_clips WHERE owner=${id}`),
    plans: await rows(
      sql`SELECT environment,product,purchased_at,expires_at,revoked,auto_renew,grace_until FROM sidewave_subscriptions WHERE owner=${id}`,
    ),
    payments:
      await rows(sql`SELECT e.environment,e.product,e.kind,e.occurred_at FROM sidewave_store_events e
    JOIN sidewave_subscriptions s USING(environment,original_id) WHERE s.owner=${id}`),
    duo: await rows(
      sql`SELECT environment,owner,listener,accepted FROM sidewave_duo WHERE owner=${id} OR listener=${id}`,
    ),
    devices: await rows(sql`SELECT label,alerts,seen FROM sidewave_devices WHERE owner=${id}`),
    downloads:
      await rows(sql`SELECT d.label,g.track,g.expires FROM sidewave_downloads g JOIN sidewave_devices d
    ON d.id=g.device AND d.owner=g.owner WHERE g.owner=${id}`),
    listening: await rows(sql`SELECT joined,seen FROM sidewave_participants WHERE listener=${id}`),
  };
}

export async function privacy(req: Request) {
  try {
    const { user, session } = await getServerUserSession(req);
    const id = user.id;
    if (session.passwordChangeRequired || req.headers.get("X-Sidewave-Account") !== String(id))
      return report("Sign in to the correct account.", 403);
    const parsed = actions.safeParse(await req.json().catch(() => null));
    if (!parsed.success) return report("Check your password and confirmation.", 400);
    const input = parsed.data;
    return await db.transaction().execute(async (tx) => {
      const row = (
        await sql<{
          passwordHash: string;
          email: string;
          erasureRef: string;
        }>`SELECT password_hash,u.email,u.erasure_ref
     FROM users u JOIN user_passwords p ON p.user_id=u.id JOIN sessions s ON s.user_id=u.id
     WHERE u.id=${id} AND s.id=${session.id} AND s.expires_at>now() FOR UPDATE`.execute(tx)
      ).rows[0];
      if (!row) return report("Sign in again.", 401);
      const attempts =
        await sql`SELECT owner FROM sidewave_privacy_attempts WHERE owner=${id} AND attempted_at>now()-interval '15 minutes' LIMIT 5`.execute(
          tx,
        );
      if (attempts.rows.length >= 5) return report("Wait 15 minutes before trying again.", 429);
      if (!(await compare(input.password, row.passwordHash))) {
        await sql`INSERT INTO sidewave_privacy_attempts(owner) VALUES(${id})`.execute(tx);
        return report("Check your current password.", 403);
      }
      await sql`DELETE FROM sidewave_privacy_attempts WHERE owner=${id}`.execute(tx);
      if (input.action === "export") return Response.json(await accountData(tx, id), { headers });
      if (input.action === "media") {
        const item = (
          await sql<{
            kind: string;
            media: Uint8Array;
          }>`SELECT kind,media FROM sidewave_clips WHERE owner=${id} AND id=${input.id} AND media IS NOT NULL`.execute(
            tx,
          )
        ).rows[0];
        if (!item) return report("Recording unavailable.", 404);
        return new Response(new Uint8Array(item.media), {
          headers: { ...headers, "Content-Type": item.kind === "video" ? "video/mp4" : "audio/mpeg" },
        });
      }
      await sql`INSERT INTO sidewave_erasures(ref) VALUES(${row.erasureRef}) ON CONFLICT DO NOTHING`.execute(
        tx,
      );
      await sql`DELETE FROM login_attempts WHERE lower(email)=lower(${row.email})`.execute(tx);
      await sql`DELETE FROM sidewave_recovery_requests WHERE address_digest=${addressKey(row.email)}`.execute(
        tx,
      );
      await sql`DELETE FROM users WHERE id=${id}`.execute(tx);
      const response = Response.json({ deleted: true }, { headers });
      clearServerSession(response);
      return response;
    });
  } catch (e) {
    if (e instanceof NotAuthenticatedError) return report("Sign in again.", 401);
    return report("Could not complete the request. Try again.", 500);
  }
}
