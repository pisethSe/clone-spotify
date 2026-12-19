import { z } from "zod";

const id=z.string().regex(/^[a-z0-9-]{1,120}$/);
const rgb=z.string().regex(/^#[a-fA-F0-9]{6}$/);
export const schema=z.object({
  q:z.string().trim().max(180).default(""),
  genre:z.string().trim().min(1).max(80).optional(),
  artist:id.optional(),album:id.optional(),track:id.optional(),
  limit:z.coerce.number().int().min(1).max(50).default(24),
  offset:z.coerce.number().int().min(0).max(1000000).default(0)
}).strict();

export const item=z.object({
  verified:z.boolean(),releasedOn:z.string().date().nullable(),
  id,title:z.string(),artistId:id,artist:z.string(),artistBio:z.string(),artistMark:z.string(),
  artistColor:rgb,artistGenre:z.string(),genre:z.string(),albumId:id,album:z.string(),
  kind:z.enum(["Single","EP","Album"]),color:rgb,trackNumber:z.number().int().positive(),
  durationMs:z.number().int().positive(),audio:z.string().regex(/^(?:\/_cdn\/static\/[a-zA-Z0-9_-]+\.mp3|apple:[0-9]+)$/),
});
export const catalogPage=z.object({
  items:z.array(item),nextOffset:z.number().int().nonnegative().nullable()
});
export type OutputType=z.infer<typeof catalogPage>;
export type CatalogTrack=z.infer<typeof item>;

export async function getCatalog(query:z.input<typeof schema>={},signal?:AbortSignal):Promise<OutputType>{
  const params=new URLSearchParams();
  for(const [key,value] of Object.entries(schema.parse(query))){
    if(value!==undefined&&value!=="")params.set(key,String(value));
  }
  const r=await fetch("/_api/catalog?"+params,{signal});
  if(!r.ok)throw new Error("Couldn’t load the music catalog.");
  return catalogPage.parse(await r.json());
}
