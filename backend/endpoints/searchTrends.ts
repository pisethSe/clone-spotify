import { sql } from "kysely";
import { db } from "../helpers/db";

// A listener has one vote per track for seven days. Never return query strings,
// listener IDs or small counts, even when a client crafts a search request.
export async function trends(request: Request) {
  if (new URL(request.url).search) {
    return Response.json({error:"This list does not accept filters."},{status:400});
  }
  try {
    const result = await sql<{ id: string }>`
      SELECT t.id
      FROM sidewave_listener_state AS l
      CROSS JOIN LATERAL jsonb_array_elements(l.data->'searchActivity'->'picks') AS p
      JOIN sidewave_tracks t ON t.id=p->>'id' AND t.published
      WHERE l.data->'searchActivity'->>'enabled'='true'
        AND (p->>'at')::timestamptz BETWEEN now() - interval '7 days' AND now()
      GROUP BY t.id
      HAVING count(DISTINCT l.user_id) >= 3
      ORDER BY count(DISTINCT l.user_id) DESC, t.id
      LIMIT 8`.execute(db);
    return Response.json({ids:result.rows.map(r=>r.id)}, { headers:{"Cache-Control":"no-store"} });
  } catch {
    return Response.json({error:"Trends unavailable."},{status:503});
  }
}
