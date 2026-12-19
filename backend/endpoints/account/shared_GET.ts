import {sql} from "kysely";
import {db} from "../../helpers/db";
import {sharedRequest,SharedFailure} from "../../helpers/sharedSession";
import {schema,sharedResults,type SharedPlaylist} from "./shared_GET.schema";

export function handle(request:Request){
  return sharedRequest(request,async user=>{
    const params=new URL(request.url).searchParams;
    const parsed=schema.safeParse(Object.fromEntries(params));
    if(!parsed.success||params.size>1)throw new SharedFailure(400,"Invalid playlist.");
    const id=parsed.data.id;
    // One snapshot. The library list omits member information. Only the owner
    // can see outstanding invitations, and the code is never returned here.
    const rows=await sql<SharedPlaylist>`
      SELECT p.id,p.name,p.revision,
        CASE WHEN p.owner_id=${user} THEN 'owner' ELSE m.role END AS role,
        COALESCE((SELECT jsonb_agg(i.track_id ORDER BY i.position)
          FROM sidewave_playlist_items i WHERE i.playlist_id=p.id),'[]'::jsonb) AS "releaseIds",
        CASE WHEN ${!!id} THEN (
          SELECT jsonb_agg(jsonb_build_object('id',u.id,'name',u.display_name,'role',
            CASE WHEN u.id=p.owner_id THEN 'owner' ELSE other.role END)
            ORDER BY (u.id=p.owner_id) DESC,u.display_name,u.id)
          FROM users u LEFT JOIN sidewave_playlist_members other
            ON other.user_id=u.id AND other.playlist_id=p.id
          WHERE u.id=p.owner_id OR other.user_id IS NOT NULL
        ) ELSE '[]'::jsonb END AS members,
        CASE WHEN ${!!id} AND p.owner_id=${user} THEN COALESCE((
          SELECT jsonb_agg(jsonb_build_object('id',v.id,'role',v.role,'expires',v.expires_at)
            ORDER BY v.expires_at)
          FROM sidewave_playlist_invites v
          WHERE v.playlist_id=p.id AND v.expires_at>now()
        ),'[]'::jsonb) ELSE '[]'::jsonb END AS invites
      FROM sidewave_shared_playlists p LEFT JOIN sidewave_playlist_members m
        ON m.playlist_id=p.id AND m.user_id=${user}
      WHERE (p.owner_id=${user} OR m.user_id IS NOT NULL)
        ${id ? sql`AND p.id=${id}` : sql``}
      ORDER BY p.updated_at DESC,p.id
    `.execute(db);
    if(id&&!rows.rows.length)throw new SharedFailure(404,"This shared playlist is no longer available.");
    return sharedResults.parse({playlists:rows.rows});
  });
}
