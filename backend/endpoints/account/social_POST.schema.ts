import {z} from "zod";
import {decodeSocial,episodeKey} from "./social_GET.schema";
const id=z.number().int().positive().max(2147483647);
const nonce=z.string().uuid();
const song=z.string().regex(/^[a-z0-9-]{1,120}$/);
const attachment=z.discriminatedUnion("type",[
 z.object({type:z.literal("song"),id:song}).strict(),
 z.object({type:z.literal("playlist"),name:z.string().trim().min(1).max(60),
  tracks:z.array(song).min(1).max(100).refine(v=>new Set(v).size===v.length)}).strict(),
 z.object({type:z.literal("party"),id:z.string().uuid()}).strict()
]);
export const schema=z.discriminatedUnion("action",[
 z.object({action:z.literal("profile"),revision:z.number().int().min(0).max(2147483646),
   name:z.string().trim().min(1).max(32),handle:z.string().trim().toLowerCase().regex(/^[a-z0-9_]{3,24}$/),
   bio:z.string().trim().max(160),private:z.boolean(),listed:z.boolean(),
   messages:z.enum(["mutual","everyone","none"]),alerts:z.boolean()}).strict(),
 z.object({action:z.enum(["follow","unfollow","approve","decline","remove","block","unblock"]),who:id}).strict(),
 z.object({action:z.literal("message"),who:id,body:z.string().trim().min(1).max(1500),nonce,attachment:attachment.optional()}).strict(),
 z.object({action:z.literal("read"),who:id,through:id}).strict(),
 z.object({action:z.literal("dismiss"),id}).strict(),
 z.object({action:z.literal("seen"),through:id}).strict(),
 z.object({action:z.literal("comment"),episode:episodeKey,body:z.string().trim().min(1).max(1000),parent:id.optional(),nonce}).strict(),
 z.object({action:z.literal("like"),ref:id,value:z.boolean()}).strict(),
 z.object({action:z.literal("delete"),ref:id}).strict(),
 z.object({action:z.literal("report"),kind:z.enum(["profile","message","comment"]),ref:id,
  reason:z.enum(["Spam","Harassment","Hate speech","Other"])}).strict(),
 z.object({action:z.literal("review"),ref:id,status:z.enum(["reviewed","dismissed","removed"])}).strict()
]);
export type SocialChange=z.infer<typeof schema>;
export type OutputType={ok:true;id?:number};
export async function changeSocial(user:number,input:SocialChange):Promise<OutputType>{
  return decodeSocial(await fetch("/_api/account/social",{method:"POST",credentials:"include",headers:{
    "Content-Type":"application/json","X-Sidewave-Account":String(user)
  },body:JSON.stringify(schema.parse(input))}));
}
