import { z } from "zod";
import { sql } from "kysely";
import { db } from "../../helpers/db";
import { sharedRequest, SharedFailure } from "../../helpers/sharedSession";
import { pushConfigured } from "../../helpers/push";
import { signal } from "../../helpers/live";
const category = z.enum(["messages", "parties", "social", "discussion"]);
const payload = z.discriminatedUnion("action", [
  z.object({ action: z.literal("get") }).strict(),
  z.object({ action: z.literal("toggle"), category, enabled: z.boolean() }).strict(),
  z.object({ action: z.literal("master"), enabled: z.boolean() }).strict(),
  z.object({ action: z.literal("register"), token: z.string().regex(/^(?:[a-f0-9]{2}){32,100}$/) }).strict(),
  z.object({ action: z.literal("disable") }).strict(),
]);
export function preferences(request: Request) {
  return sharedRequest(request, async (user, session) => {
    const parsed = payload.safeParse(await request.json().catch(() => null));
    if (!parsed.success) throw new SharedFailure(400, "Check the notification setting.");
    const data = parsed.data;
    const result = await db.transaction().execute(async (tx) => {
      if (
        !(await sql`SELECT 1 FROM sidewave_profiles WHERE user_id=${user} FOR UPDATE`.execute(tx)).rows.length
      )
        throw new SharedFailure(403, "Set up your community profile first.");
      if (data.action === "toggle") {
        const change = data.enabled
          ? sql`array_remove(muted_categories,${data.category})`
          : sql`array_append(array_remove(muted_categories,${data.category}),${data.category})`;
        await sql`UPDATE sidewave_profiles SET muted_categories=${change} WHERE user_id=${user}`.execute(tx);
      }
      if (data.action === "master")
        await sql`UPDATE sidewave_profiles SET alerts=${data.enabled},revision=revision+1 WHERE user_id=${user}`.execute(
          tx,
        );
      if (data.action === "register") {
        await sql`DELETE FROM sidewave_push WHERE token=${data.token} AND session_id<>${session}`.execute(tx);
        await sql`INSERT INTO sidewave_push(session_id,token) VALUES(${session},${data.token})
       ON CONFLICT(session_id) DO UPDATE SET token=excluded.token,bound_at=now()`.execute(tx);
      }
      if (data.action === "disable")
        await sql`DELETE FROM sidewave_push WHERE session_id=${session}`.execute(tx);
      return (
        await sql`SELECT alerts AS enabled,muted_categories AS muted,
    EXISTS(SELECT 1 FROM sidewave_push WHERE session_id=${session}) AS registered
    FROM sidewave_profiles WHERE user_id=${user}`.execute(tx)
      ).rows[0] as object;
    });
    if (data.action !== "get") signal(user);
    return { ...result, configured: pushConfigured() };
  });
}
