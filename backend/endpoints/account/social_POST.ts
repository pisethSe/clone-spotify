import {signal} from "../../helpers/live";
import {sql} from "kysely";
import {db} from "../../helpers/db";
import {sharedRequest, SharedFailure as Failure} from "../../helpers/sharedSession";
import {alert,conflicted,denied,missing,person,self,visible,type Tx} from "../../helpers/socialStore";
import {schema,type SocialChange,type OutputType} from "./social_POST.schema";

async function cancelInvites(tx:Tx,user:number,who:number){
 await sql`DELETE FROM sidewave_friend_invites WHERE (sender=${user} AND recipient=${who}) OR (recipient=${user} AND sender=${who})`.execute(tx);
}

async function post(tx:Tx,user:number,input:SocialChange):Promise<OutputType>{
 const ok={ok:true} as const;
 if(input.action==="profile"){
   const {name,handle,bio,listed,messages,alerts,revision}=input;
   const saved=revision===0
      ? await sql`INSERT INTO sidewave_profiles(user_id,name,handle,bio,private,listed,messages,alerts)
           VALUES(${user},${name},${handle},${bio},${input.private},${listed},${messages},${alerts})
           ON CONFLICT(user_id) DO NOTHING RETURNING user_id`.execute(tx)
      : await sql`UPDATE sidewave_profiles SET name=${name},handle=${handle},bio=${bio},private=${input.private},
           listed=${listed},messages=${messages},alerts=${alerts},revision=revision+1
           WHERE user_id=${user} AND revision=${revision} RETURNING user_id`.execute(tx);
   if(!saved.rows.length)throw new Failure(409,"Your profile changed on another device. Refresh to reload it.");
   if(messages==="none")await sql`DELETE FROM sidewave_friend_invites WHERE recipient=${user} OR sender=${user}`.execute(tx);
   return ok;
 }

 // Consistent lock order serializes follows, blocks and direct contact.
 const other="who" in input?input.who:user;
 const locked=await sql<{id:number}>`SELECT user_id AS id FROM sidewave_profiles
    WHERE user_id IN (${user},${other}) ORDER BY user_id FOR UPDATE`.execute(tx);
 if(!locked.rows.some(r=>r.id===user))throw new Failure(403,"Create a community profile first.");
 if("who" in input){
   if(input.who===user||locked.rows.length!==2)throw missing();
   const who=input.who;
   if(input.action==="unblock"){
     await sql`DELETE FROM sidewave_blocks WHERE actor=${user} AND target=${who}`.execute(tx);
     return ok;
   }
   if(input.action==="block"){
     await cancelInvites(tx,user,who);
     await sql`DELETE FROM sidewave_mix_hearts WHERE (actor=${user} AND listener=${who}) OR (actor=${who} AND listener=${user})`.execute(tx);
     await sql`INSERT INTO sidewave_blocks(actor,target) VALUES(${user},${who}) ON CONFLICT DO NOTHING`.execute(tx);
     await sql`DELETE FROM sidewave_participants WHERE listener=${who}
       AND room IN (SELECT room FROM sidewave_participants WHERE listener=${user})`.execute(tx);
     await sql`DELETE FROM sidewave_duo WHERE (owner=${user} AND listener=${who})
         OR (owner=${who} AND listener=${user})`.execute(tx);
     await sql`DELETE FROM sidewave_follows WHERE (follower=${user} AND target=${who})
         OR (follower=${who} AND target=${user})`.execute(tx);
     await sql`DELETE FROM sidewave_alerts WHERE (recipient=${user} AND actor=${who})
         OR (recipient=${who} AND actor=${user})`.execute(tx);
     await sql`UPDATE sidewave_messages SET seen=true WHERE (recipient=${user} AND sender=${who})
         OR (recipient=${who} AND sender=${user})`.execute(tx);
     return ok;
   }
   const target=await person(tx,user,who);
   switch(input.action){
    case "follow":{
      const row=await sql`INSERT INTO sidewave_follows(follower,target,accepted)
        VALUES(${user},${who},${!target.private}) ON CONFLICT DO NOTHING RETURNING follower`.execute(tx);
      if(row.rows.length)await alert(tx,who,user,target.private?"request":"follow");
      break;
    }
    case "approve":
    case "decline":
    case "remove":
    case "unfollow":{
      const from=input.action==="unfollow"?user:who;
      const to=input.action==="unfollow"?who:user;
      const op=input.action==="approve"?sql`UPDATE sidewave_follows SET accepted=true`:sql`DELETE FROM sidewave_follows`;
      const changed=await sql`${op} WHERE follower=${from} AND target=${to}
        ${input.action==="unfollow"?sql``:sql`AND accepted=${input.action==="remove"}`} RETURNING follower`.execute(tx);
      if(!changed.rows.length)throw conflicted();
      if(input.action!=="approve")await cancelInvites(tx,user,who);
      await sql`DELETE FROM sidewave_alerts WHERE (actor=${from} AND recipient=${to} AND kind IN ('request','follow'))
        OR (actor=${to} AND recipient=${from} AND kind='approved')`.execute(tx);
      if(input.action==="approve")await alert(tx,who,user,"approved");
      break;
    }
    case "message":{
      if(!target.canMessage)throw new Failure(403,"Messaging is restricted by privacy settings.");
      const existing=(await sql<{id:number,body:string,recipient:number,same:boolean}>`SELECT id,body,recipient,
           attachment IS NOT DISTINCT FROM ${input.attachment?JSON.stringify(input.attachment):null}::jsonb AS same FROM sidewave_messages
         WHERE sender=${user} AND nonce=${input.nonce}`.execute(tx)).rows[0];
      if(existing){
        if(!existing.same||existing.recipient!==who||existing.body!==input.body)throw conflicted();
        return {...ok,id:existing.id};
      }
      const a=input.attachment;
      if(a?.type==="party"){
        const found=await sql`SELECT r.id FROM sidewave_rooms r JOIN sidewave_participants p ON p.room=r.id
          WHERE r.id=${a.id} AND r.host=${user} AND p.listener=${user} AND p.seen>now()-interval '18 seconds'`.execute(tx);
        if(!found.rows.length)throw new Failure(409,"Return to your listening session and invite from Listeners.");
      }else if(a){
        const ids=a.type==="song"?[a.id]:a.tracks;
        const tracks=await sql`SELECT id FROM sidewave_tracks WHERE published AND id IN (${sql.join(ids)}) FOR SHARE`.execute(tx);
        if(tracks.rows.length!==ids.length)throw new Failure(422,"A track is no longer available.");
      }
      const id=(await sql<{id:number}>`INSERT INTO sidewave_messages(sender,recipient,body,nonce,attachment)
       VALUES(${user},${who},${input.body},${input.nonce},${a?JSON.stringify(a):null}::jsonb) RETURNING id`.execute(tx)).rows[0].id;
      await alert(tx,who,user,"message",id,undefined,a?.type==="party"?"parties":"messages");
      return {...ok,id};
    }
    case "read":
      await sql`UPDATE sidewave_messages SET seen=true WHERE sender=${who}
        AND recipient=${user} AND id<=${input.through} AND NOT seen`.execute(tx);
      await sql`UPDATE sidewave_alerts SET seen=true WHERE recipient=${user}
        AND actor=${who} AND kind='message' AND ref<=${input.through}`.execute(tx);
      break;
   }
   return ok;
 }

 if(input.action==="dismiss"){
   await sql`UPDATE sidewave_alerts SET seen=true WHERE id=${input.id} AND recipient=${user}`.execute(tx);
   return ok;
 }
 if(input.action==="seen"){
   await sql`UPDATE sidewave_alerts SET seen=true WHERE recipient=${user} AND id<=${input.through}`.execute(tx);
   return ok;
 }
 if(input.action==="review"){
   if(!(await self(tx,user))?.admin)throw denied();
   const report=(await sql<{kind:string,ref:number}>`UPDATE sidewave_reports
      SET reviewer=${user},reviewed_at=now(),status=${input.status}
      WHERE id=${input.ref} AND status='open' RETURNING kind,ref`.execute(tx)).rows[0];
   if(!report)throw conflicted();
   if(input.status==="removed"){
     if(report.kind!=="comment")throw denied();
     await erase(tx,report.ref);
   }
   return ok;
 }

 if(input.action==="comment"){
   const parent=input.parent??null;
   const existing=(await sql<{id:number,body:string,episode:string,parent:number|null}>`SELECT id,body,episode,parent
     FROM sidewave_comments WHERE author=${user} AND nonce=${input.nonce}`.execute(tx)).rows[0];
   if(existing){
     if(existing.body!==input.body||existing.episode!==input.episode||existing.parent!==parent)throw conflicted();
     return {...ok,id:existing.id};
   }
   const root=parent?await comment(tx,user,parent):null;
   if(root&&(root.episode!==input.episode||root.parent))throw missing();
   const id=(await sql<{id:number}>`INSERT INTO sidewave_comments(author,episode,body,parent,nonce)
     VALUES(${user},${input.episode},${input.body},${parent},${input.nonce}) RETURNING id`.execute(tx)).rows[0].id;
   if(root)await alert(tx,root.author,user,"reply",id,input.episode);
   return {...ok,id};
 }
 if(input.action==="delete"){
   const result=await sql`SELECT id FROM sidewave_comments WHERE id=${input.ref} AND author=${user} AND body IS NOT NULL FOR UPDATE`.execute(tx);
   if(!result.rows.length)throw missing();
   await erase(tx,input.ref);
   return ok;
 }
 if(input.action==="like"){
   const row=await comment(tx,user,input.ref);
   if(input.value){
     const added=await sql`INSERT INTO sidewave_likes(actor,comment_id) VALUES(${user},${input.ref})
       ON CONFLICT DO NOTHING RETURNING actor`.execute(tx);
     if(added.rows.length)await alert(tx,row.author,user,"like",input.ref,row.episode);
   }else{
     await sql`DELETE FROM sidewave_likes WHERE actor=${user} AND comment_id=${input.ref}`.execute(tx);
     await sql`DELETE FROM sidewave_alerts WHERE actor=${user} AND ref=${input.ref} AND kind='like'`.execute(tx);
   }
   return ok;
 }
 if(input.action==="report"){
   let subject:number,evidence:string;
   if(input.kind==="profile"){
     const p=await person(tx,user,input.ref);
     subject=p.id;evidence=[p.name,"@"+p.handle,p.bio].filter(Boolean).join(" · ");
   }else if(input.kind==="message"){
     const row=(await sql<{sender:number,body:string}>`SELECT sender,body FROM sidewave_messages
       WHERE id=${input.ref} AND recipient=${user}`.execute(tx)).rows[0];
     if(!row)throw missing();
     subject=row.sender;evidence=row.body;
   }else{
     const row=await comment(tx,user,input.ref);
     subject=row.author;evidence=row.body;
   }
   if(subject===user)throw denied();
   await sql`INSERT INTO sidewave_reports(reporter,subject,kind,ref,reason,evidence)
     VALUES(${user},${subject},${input.kind},${input.ref},${input.reason},${evidence})
     ON CONFLICT DO NOTHING`.execute(tx);
   return ok;
 }
 throw denied();
}
async function comment(tx:Tx,user:number,id:number){
 const row=(await sql<{author:number;body:string;parent:number|null;episode:string}>`
   SELECT c.author,c.body,c.parent,c.episode FROM sidewave_comments c
    LEFT JOIN sidewave_comments root ON root.id=c.parent
    WHERE c.id=${id} AND c.body IS NOT NULL AND ${visible(user,sql.ref("c.author"))}
      AND ${visible(user,sql.ref("root.author"))} FOR UPDATE OF c`.execute(tx)).rows[0];
 if(!row)throw missing();
 return row;
}
async function erase(tx:Tx,ref:number){
 await sql`UPDATE sidewave_comments SET body=NULL WHERE id=${ref}`.execute(tx);
 await sql`DELETE FROM sidewave_alerts WHERE kind IN ('reply','like') AND ref=${ref}`.execute(tx);
 await sql`DELETE FROM sidewave_likes WHERE comment_id=${ref}`.execute(tx);
}
export function handle(request:Request){
 return sharedRequest(request,async user=>{
   if(request.headers.get("content-type")?.split(";")[0].trim().toLowerCase()!=="application/json")
     throw new Failure(415,"Expected JSON.");
   const body=await request.text();
   if(body.length>12000)throw new Failure(413,"Request too large.");
   let raw:unknown;
   try{raw=JSON.parse(body);}catch{throw new Failure(400,"Invalid JSON.");}
   const result=schema.safeParse(raw);
   if(!result.success)throw new Failure(400,"Check the handle, message or other fields.");
   try{
     const out=await db.transaction().execute(tx=>post(tx,user,result.data));
     signal(user);
     if("who" in result.data)signal(result.data.who);
     return out;
   }
   catch(e){
     if((e as {code?:string}).code==="23505")throw new Failure(409,"That handle is taken. Choose another.");
     throw e;
   }
 });
}
