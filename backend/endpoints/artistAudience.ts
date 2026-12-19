import { sql } from "kysely";
import { db } from "../helpers/db";

// Only public recordings with at least three distinct opted-in listeners
// are counted. The client cannot request a narrower time window or cohort.
export async function audience(request: Request) {
  const params = new URL(request.url).searchParams;
  const artist = params.get("artist");
  const headers = { "Cache-Control": "no-store" };
  if (params.size !== 1 || !artist || !/^[a-z0-9-]{1,120}$/.test(artist))
    return Response.json(
      { error: "Choose one artist." },
      { headers, status: 400 },
    );
  try {
    const rows = await sql<{
      listeners: number;
      plays: number;
      tracks: { id: string; plays: number }[];
    }>`
    WITH recent AS (
      SELECT DISTINCT l.user_id,t.id,(p->>'playedAt')::timestamptz AS moment
      FROM sidewave_listener_state l
      CROSS JOIN LATERAL jsonb_array_elements(l.data->'plays') p
      JOIN sidewave_tracks t ON t.id=p->>'releaseId' AND t.published
      JOIN sidewave_albums a ON a.id=t.album_id
      WHERE a.artist_id=${artist} AND l.data->'artistPrefs'->>'contribute'='true'
        AND (p->>'playedAt')::timestamptz BETWEEN now()-interval '28 days' AND now()
    ), popular AS (
      SELECT id,count(*)::integer AS plays FROM recent GROUP BY id
      HAVING count(DISTINCT user_id)>=3
    )
    SELECT count(DISTINCT user_id)::integer AS listeners,count(*)::integer AS plays,
       coalesce((SELECT json_agg(popular ORDER BY plays DESC,id) FROM popular),'[]') AS tracks
    FROM recent HAVING count(DISTINCT user_id)>=3`.execute(db);
    return Response.json(
      { days: 28, summary: rows.rows[0] ?? null },
      { headers },
    );
  } catch {
    return Response.json(
      { error: "Audience data unavailable." },
      { headers, status: 503 },
    );
  }
}
