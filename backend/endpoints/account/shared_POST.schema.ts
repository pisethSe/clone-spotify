import {z} from "zod";
import {access, readResponse} from "./shared_GET.schema";

const name=z.string().trim().min(1).max(60);
const order=z.array(z.string().regex(/^[a-z0-9-]{1,120}$/)).max(100)
  .refine(ids=>new Set(ids).size===ids.length);
const current={id:z.string().uuid(),revision:z.number().int().positive()};
const member=z.number().int().positive();
export const schema=z.discriminatedUnion("action",[
  z.object({action:z.literal("create"),name,releaseIds:order}).strict(),
  z.object({action:z.literal("join"),code:z.string().trim().toLowerCase().uuid()}).strict(),
  z.object({action:z.literal("edit"),...current,name,releaseIds:order}).strict(),
  z.object({action:z.literal("invite"),...current,role:access}).strict(),
  z.object({action:z.literal("revoke"),...current,inviteId:z.string().uuid()}).strict(),
  z.object({action:z.literal("role"),...current,member,role:access}).strict(),
  z.object({action:z.literal("remove"),...current,member}).strict(),
  z.object({action:z.literal("delete"),...current}).strict(),
  z.object({action:z.literal("leave"),...current}).strict()
]);
export type SharedAction=z.infer<typeof schema>;
const receipt=z.object({id:z.string().uuid(),revision:z.number().int(),code:z.string().uuid().optional(),expires:z.string().optional()});
export type OutputType=z.infer<typeof receipt>;
export async function changeShared(account:number,input:SharedAction):Promise<OutputType>{
  const result=await fetch("/_api/account/shared",{
    method:"POST",credentials:"include",headers:{"Content-Type":"application/json","X-Sidewave-Account":String(account)},
    body:JSON.stringify(schema.parse(input))
  });
  return receipt.parse(await readResponse(result));
}
