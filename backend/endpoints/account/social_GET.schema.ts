import {z} from "zod";
import {socialEpisodes} from "../../helpers/socialEpisodes";
export const episodeKey=z.string().max(245).refine(key=>socialEpisodes.has(key));
export const listMode=z.enum(["discover","following","followers","requests","blocked"]);
const id=z.coerce.number().int().positive().max(2147483647);
export const schema=z.object({
  view:z.enum(["inbox","people","person","chat","comments","notifications","settings","moderation"]),
  who:id.optional(),episode:episodeKey.optional(),q:z.string().trim().max(60).optional(),
  mode:listMode.optional(),before:id.optional(),offset:z.coerce.number().int().min(0).max(1000000).optional()
}).strict();
export type SocialQuery=z.infer<typeof schema>;
export type Person={hasMix?:boolean;id:number;handle:string;name:string;bio?:string|null;private?:boolean;
  relation?:"none"|"pending"|"following";followsYou?:boolean;canMessage?:boolean;
  followers?:number|null;following?:number|null};
export type Self=Person & {listed:boolean;messages:"mutual"|"everyone"|"none";alerts:boolean;revision:number;private:boolean;bio:string;admin:boolean};
export type Row=Person & {author?:number;sender?:number;recipient?:number;body?:string;sentAt?:string;
  seen?:boolean;kind?:string;episode?:string;unread?:number;parent?:number;quote?:string;liked?:boolean;
  likes?:number;reason?:string;evidence?:string;ref?:number};
export type OutputType={cursor?:string;messagesUnread?:number;hostRoom?:string;me:Self|null;person?:Person;rows:Row[];more?:boolean;unread:number;requests:number};
export class SocialError extends Error {
  constructor(public status:number,message:string){super(message);}
}
export async function decodeSocial(res:Response){
  const data=await res.json().catch(()=>null);
  if(!res.ok||!data)throw new SocialError(res.status,data?.error??"Could not load the community.");
  return data;
}
export async function getSocial(user:number,query:SocialQuery,signal?:AbortSignal):Promise<OutputType>{
  const args=new URLSearchParams();
  for(const [key,v] of Object.entries(schema.parse(query)))if(v!==undefined)args.set(key,String(v));
  return decodeSocial(await fetch("/_api/account/social?"+args,{cache:"no-store",signal,credentials:"include",headers:{"X-Sidewave-Account":String(user)}}));
}
