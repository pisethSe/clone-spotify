import {z} from "zod";

export const schema=z.object({id:z.string().uuid().optional()}).strict();
export const access=z.enum(["editor","viewer"]);
const role=z.enum(["owner","editor","viewer"]);
const entry=z.object({
  id:z.string().uuid(), name:z.string(), revision:z.number().int(), role,
  releaseIds:z.array(z.string()),
  members:z.array(z.object({id:z.number().int(),name:z.string(),role})),
  invites:z.array(z.object({id:z.string().uuid(),role:access,expires:z.string()}))
});
export const sharedResults=z.object({playlists:z.array(entry)});
export type SharedPlaylist=z.infer<typeof entry>;
export type OutputType=z.infer<typeof sharedResults>;

export class PlaylistError extends Error {
  constructor(public status:number,message:string){super(message);}
}

export async function readResponse(res:Response){
  if(res.ok)return res.json();
  const message=await res.json().catch(()=>null);
  throw new PlaylistError(res.status,message?.error||"Could not reach shared playlists.");
}
export async function getShared(account:number,id?:string,signal?:AbortSignal):Promise<OutputType>{
  const path="/_api/account/shared"+(id?"?id="+encodeURIComponent(id):"");
  const res=await fetch(path,{signal,credentials:"include",cache:"no-store",headers:{"X-Sidewave-Account":String(account)}});
  return sharedResults.parse(await readResponse(res));
}
