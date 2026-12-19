import {sql} from "kysely";
import {db} from "../helpers/db";
import {schema,catalogPage} from "./catalog_GET.schema";

// Search tokens are values, including literal SQL wildcard characters.
export async function handle(request:Request){
  const params=new URL(request.url).searchParams;
  const parsed=schema.safeParse(Object.fromEntries(params));
  if(!parsed.success || params.size!==new Set(params.keys()).size)
    return Response.json({error:"Invalid catalog filters."},{status:400});
  const {q,track,album,artist,genre,limit,offset}=parsed.data;
  try{
    let query=db.selectFrom("sidewaveTracks as t")
      .innerJoin("sidewaveAlbums as a","a.id","t.albumId")
      .innerJoin("sidewaveArtists as s","s.id","a.artistId")
      .select(["t.id","t.title","t.genre","t.durationMs","t.trackNumber","t.previewPath as audio",
        "a.id as albumId","a.title as album","a.kind","a.color","s.name as artist","s.id as artistId",
        "s.initials as artistMark","s.bio as artistBio","s.color as artistColor","s.genre as artistGenre"])
      .select([
        sql<boolean>`coalesce((select verified from sidewave_artist_profiles where artist_id=s.id),false)`.as("verified"),
        sql<string|null>`(select to_char(released_on,'YYYY-MM-DD') from sidewave_release_dates where album_id=a.id)`.as("releasedOn")
      ])
      .where("t.published","=",true);
    if(artist)query=query.where("s.id","=",artist);
    if(album)query=query.where("a.id","=",album);
    if(track)query=query.where("t.id","=",track);
    if(genre)query=query.where(sql<boolean>`lower(t.genre) = lower(${genre})`);
    const terms=q.normalize("NFD").replace(/\p{Diacritic}/gu,"").toLowerCase().replace(/\bthe weekend\b/g,"the weeknd").split(/\s+/).filter(Boolean);
    if(terms.length){
      // Bind each literal LIKE pattern separately. Matching every term allows
      // title, artist, album and genre words in any order.
      const filters=[...new Set(terms)].map(word=>{
        const literal=word.replace(/[!%_]/g,"!$&");
        return sql`idx.terms LIKE ${"%"+literal+"%"} ESCAPE '!'`;
      });
      query=query.where(sql<boolean>`t.id IN (
        SELECT idx.track_id FROM sidewave_track_search idx
        WHERE ${sql.join(filters,sql` AND `)}
      )`);
    }
    const rows=await (album?query.orderBy("t.trackNumber"):query.orderBy("t.sortOrder"))
      .orderBy("t.id").limit(limit+1).offset(offset).execute();
    return Response.json(catalogPage.parse({
      items:rows.slice(0,limit),nextOffset:rows.length>limit ? offset+limit : null,
    }),{headers:{"Cache-Control":"public, max-age=30"}});
  }catch{
    return Response.json({error:"Catalog temporarily unavailable."},{status:503});
  }
}
