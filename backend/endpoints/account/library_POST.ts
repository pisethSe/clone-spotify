import { sql } from "kysely";
import { db } from "../../helpers/db";
import { getServerUserSession } from "../../helpers/getServerUserSession";
import { NotAuthenticatedError, setServerSession } from "../../helpers/getSetServerSession";
import { listenerState } from "../../helpers/listenerState";
import { schema } from "./library_POST.schema";

export async function handle(request: Request) {
  const headers = { "Cache-Control": "no-store", Vary: "Cookie" };
  try {
    const { user, session } = await getServerUserSession(request);
    const expected=request.headers.get("X-Sidewave-Account");
    if(expected!==null && expected!==String(user.id))return Response.json({error:"Account changed."},{status:403,headers});
    if (session.passwordChangeRequired) return Response.json({ error: "Change your password first." }, { status: 403, headers });
    if (!request.headers.get("Content-Type")?.toLowerCase().split(";")[0].trim().match(/^application\/json$/)) {
      return Response.json({ error: "Expected JSON." }, { status: 415, headers });
    }
    const body = await request.text();
    if (body.length > 96_000) return Response.json({ error: "Library data is too large." }, { status: 413, headers });

    let decoded: unknown;
    try { decoded = JSON.parse(body); } catch {
      return Response.json({ error: "Invalid JSON." }, { status: 400, headers });
    }
    const result = schema.safeParse(decoded);
    if (!result.success) return Response.json({ error: "Invalid library data." }, { status: 400, headers });

    const { revision, data } = result.data;
    // A legacy client can delete a playlist or add tracks to an empty
    // smart list. Keep the remaining preferences and respect manual edits.
    // The update below still requires this exact revision.
    if (revision > 0 && !data.organizer) {
      const previous = await db.selectFrom("sidewaveListenerState").select("data")
        .where("userId", "=", user.id).where("revision", "=", revision).executeTakeFirst();
      const saved = previous ? listenerState.parse(previous.data).organizer : undefined;
      if (saved) {
        const current = new Map(data.playlists.map(p => [p.id, p]));
        data.organizer = {
          ...saved,
          items: saved.items.filter(item => current.has(item.id)).map(item =>
            current.get(item.id)?.releaseIds.length ? {...item, rule: undefined} : item),
        };
      }
    }
    const row = revision === 0
      ? await db.insertInto("sidewaveListenerState")
          .values({ userId: user.id, data }).onConflict(conflict => conflict.column("userId").doNothing())
          .returning("revision").executeTakeFirst()
      : await db.updateTable("sidewaveListenerState")
          // Preserve omitted fields on older clients. If they replace the order
          // alone, its old playlist name and shuffle permutation are invalid.
          .set({ data: data.queueOrder && data.queueSettings === undefined
            ? sql`(case when data->'queueOrder' is distinct from ${JSON.stringify(data.queueOrder)}::jsonb
              then data - 'queueSettings' else data end) || ${JSON.stringify(data)}::jsonb`
            : sql`data || ${JSON.stringify(data)}::jsonb`,
            revision: revision + 1, updatedAt: new Date() })
          .where("userId", "=", user.id).where("revision", "=", revision)
          .returning("revision").executeTakeFirst();
    if (!row) return Response.json({ error: "Your account changed on another device." }, { status: 409, headers });

    const response = Response.json(row, { headers });
    await setServerSession(response, {
      id: session.id,
      createdAt: session.createdAt,
      lastAccessed: session.lastAccessed.getTime(),
    });
    return response;
  } catch (error) {
    const unauthorized = error instanceof NotAuthenticatedError;
    return Response.json({ error: unauthorized ? "Sign in to continue." : "Could not save your account library." }, { status: unauthorized ? 401 : 500, headers });
  }
}
