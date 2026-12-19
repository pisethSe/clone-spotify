import { db } from "../../helpers/db";
import { getServerUserSession } from "../../helpers/getServerUserSession";
import { NotAuthenticatedError } from "../../helpers/getSetServerSession";
import { schema } from "./feedback_POST.schema";

export async function handle(request:Request) {
  const headers={"Cache-Control":"no-store",Vary:"Cookie"};
  const fail=(status:number,error:string)=>Response.json({error},{status,headers});
  try {
    const {user,session}=await getServerUserSession(request);
    const account=request.headers.get("X-Sidewave-Account");
    if(session.passwordChangeRequired || (account!==null&&account!==String(user.id)))return fail(403,"Sign in again.");
    if(request.headers.get("content-type")?.split(";")[0].trim().toLowerCase()!=="application/json")return fail(415,"Expected JSON.");
    const raw=await request.text();
    if(raw.length>8192)return fail(413,"Feedback too large.");
    let body:unknown;
    try { body=JSON.parse(raw); } catch { return fail(400,"Invalid JSON."); }
    const parsed=schema.safeParse(body);
    if(!parsed.success)return fail(400,"Check the message and category.");
    const data=parsed.data;
    const row=await db.insertInto("sidewaveFeedback").values({...data,userId:user.id})
      .onConflict(c=>c.columns(["userId","requestId"]).doNothing())
      .returning("id").executeTakeFirst();
    if(row)return Response.json(row,{status:201,headers});
    const prior=await db.selectFrom("sidewaveFeedback").select(["id","message","category"])
      .where("userId","=",user.id).where("requestId","=",data.requestId).executeTakeFirst();
    if(prior?.message!==data.message||prior.category!==data.category)return fail(409,"This request was already used.");
    return Response.json({id:prior.id},{headers});
  } catch (err) {
    return err instanceof NotAuthenticatedError?fail(401,"Sign in to send feedback."):fail(500,"Could not save feedback.");
  }
}
