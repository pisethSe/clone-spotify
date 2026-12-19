import { z } from "zod";

export const categories = ["Search", "Library", "Player", "Other"] as const;
export const schema = z.object({
  requestId:z.string().uuid(),
  category:z.enum(categories),
  message:z.string().trim().min(1).max(1000)
}).strict();
const receipt = z.object({id:z.string().uuid()});
export type OutputType = z.infer<typeof receipt>;

export async function postFeedback(body:z.infer<typeof schema>, account:number):Promise<OutputType>{
  const response=await fetch("/_api/account/feedback",{
    method:"POST", credentials:"include",
    headers:{"Content-Type":"application/json","X-Sidewave-Account":String(account)},
    body:JSON.stringify(schema.parse(body)),
  });
  if(!response.ok)throw new Error(response.status===401||response.status===403?
    "Sign in again before sending.":"Couldn’t send feedback. Please try again.");
  return receipt.parse(await response.json());
}
