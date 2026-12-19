import {cursor} from "../../helpers/live";
import {sql} from "kysely";
import {db} from "../../helpers/db";
import {sharedRequest, SharedFailure} from "../../helpers/sharedSession";
import {connection,denied,follows,identity,person,self,visible,type Tx} from "../../helpers/socialStore";
import {schema,type OutputType,type Row,type SocialQuery} from "./social_GET.schema";

const bad=()=>new SharedFailure(400,"Invalid community query.");
async function read(tx:Tx,user:number,q:SocialQuery):Promise<OutputType>{
 const me=await self(tx,user);
 if(!me)return {me:null,rows:[],unread:0,requests:0};
 const stats=(await sql<{unread:number;requests:number;messagesUnread:number;otherUnread:number}>`SELECT
   (SELECT count(*)::int FROM sidewave_messages WHERE recipient=${user} AND NOT seen) AS messages_unread,
   (SELECT count(*)::int FROM sidewave_alerts WHERE recipient=${user} AND NOT seen AND kind<>'message') AS other_unread,
   (SELECT count(*)::int FROM sidewave_alerts WHERE recipient=${user} AND NOT seen) AS unread,
   (SELECT count(*)::int FROM sidewave_follows WHERE target=${user} AND NOT accepted) AS requests`.execute(tx)).rows[0];
 const output:OutputType={me,...stats,rows:[]};
 const prior=(field:string)=>q.before?sql`AND ${sql.ref(field)}<${q.before}`:sql``;
 let rows:Row[]=[];
 switch(q.view){
  case "settings":break;
  case "person":
  case "chat":{
    if(!q.who||q.view==="chat"&&q.who===user)throw bad();
    output.person=await person(tx,user,q.who);
    if(q.view==="person"){
      output.person.hasMix=(await sql`SELECT m.listener FROM sidewave_listener_mixes m JOIN sidewave_profiles p ON p.user_id=m.listener
        WHERE m.listener=${q.who} AND (p.user_id=${user} OR (p.listed AND NOT p.private) OR ${output.person.relation==="following"})
        AND EXISTS(SELECT 1 FROM sidewave_tracks t WHERE t.published AND t.id=ANY(m.tracks))`.execute(tx)).rows.length>0;
    }
    if(q.view==="chat"){
      output.hostRoom=(await sql<{id:string}>`SELECT r.id FROM sidewave_rooms r JOIN sidewave_participants m ON m.room=r.id WHERE r.host=${user} AND m.listener=${user} AND m.seen>now()-interval '18 seconds'`.execute(tx)).rows[0]?.id;
      rows=(await sql<Row>`SELECT id,sender,recipient,body,attachment,seen,sent_at AS "sentAt"
        FROM sidewave_messages WHERE ((sender=${user} AND recipient=${q.who})
          OR (sender=${q.who} AND recipient=${user})) ${prior("id")} ORDER BY id DESC LIMIT 51`.execute(tx)).rows;
    }
    break;
  }
  case "people":{
    const term=(q.q??"").replace(/^@/,"").toLowerCase();
    if(q.mode==="blocked"){
      rows=(await sql<Row>`SELECT ${identity} FROM sidewave_profiles p
        JOIN sidewave_blocks b ON b.target=p.user_id WHERE b.actor=${user}
        ORDER BY p.handle LIMIT 51 OFFSET ${q.offset??0}`.execute(tx)).rows;
      break;
    }
    const filter=q.mode==="followers"?sql`g.accepted`:q.mode==="following"?sql`f.accepted`:
      q.mode==="requests"?sql`g.accepted=false`:sql`(p.listed OR p.handle=${term})`;
    rows=(await sql<Row>`SELECT ${identity},p.private,${connection} FROM sidewave_profiles p ${follows(user)}
      WHERE p.user_id<>${user} AND ${visible(user,sql.ref("p.user_id"))} AND ${filter}
        AND strpos(lower(p.handle||' '||p.name),${term})>0
      ORDER BY (p.handle=${term}) DESC,p.handle LIMIT 51 OFFSET ${q.offset??0}`.execute(tx)).rows;
    break;
  }
  case "inbox":{
    rows=(await sql<Row>`WITH messages AS (
      SELECT id,body,sent_at,sender,recipient,seen,
        CASE WHEN sender=${user} THEN recipient ELSE sender END AS peer
      FROM sidewave_messages WHERE sender=${user} OR recipient=${user}
    ), latest AS (
      SELECT DISTINCT ON (peer) peer,body,sent_at,sender,id,
        (count(*) FILTER (WHERE recipient=${user} AND NOT seen) OVER (PARTITION BY peer))::int AS unread
      FROM messages ORDER BY peer,id DESC
    )
    SELECT ${identity},l.body,l.unread,l.sender,l.sent_at AS "sentAt"
      FROM latest l JOIN sidewave_profiles p ON p.user_id=l.peer
      WHERE ${visible(user,sql.ref("p.user_id"))}
      ORDER BY l.id DESC LIMIT 51 OFFSET ${q.offset??0}`.execute(tx)).rows;
    break;
  }
  case "comments":{
    if(!q.episode)throw bad();
    rows=(await sql<Row>`SELECT c.id,c.author,c.parent,c.body,c.sent_at AS "sentAt",p.name,p.handle,
      left(parent.body,120) AS quote,
      (SELECT count(*)::int FROM sidewave_likes l WHERE l.comment_id=c.id AND ${visible(user,sql.ref("l.actor"))}) AS likes,
      EXISTS(SELECT 1 FROM sidewave_likes WHERE actor=${user} AND comment_id=c.id) AS liked
      FROM sidewave_comments c JOIN sidewave_profiles p ON p.user_id=c.author
       LEFT JOIN sidewave_comments parent ON parent.id=c.parent
      WHERE c.episode=${q.episode} AND c.body IS NOT NULL AND ${visible(user,sql.ref("c.author"))}
        AND ${visible(user,sql.ref("parent.author"))} ${prior("c.id")}
      ORDER BY c.id DESC LIMIT 51`.execute(tx)).rows;
    break;
  }
  case "notifications":{
    rows=(await sql<Row>`SELECT a.id,a.actor AS author,p.name,p.handle,a.kind,a.ref,a.episode,a.seen,
      (SELECT m.attachment->>'type' FROM sidewave_messages m WHERE a.kind='message' AND m.id=a.ref AND m.recipient=${user}) AS media,a.sent_at AS "sentAt"
      FROM sidewave_alerts a JOIN sidewave_profiles p ON p.user_id=a.actor
      WHERE a.recipient=${user} AND ${visible(user,sql.ref("a.actor"))} ${prior("a.id")}
      ORDER BY a.id DESC LIMIT 51`.execute(tx)).rows;
    break;
  }
  case "moderation":{
    if(!me.admin)throw denied();
    rows=(await sql<Row>`SELECT r.id,r.kind,r.reason,r.evidence,r.sent_at AS "sentAt",p.handle,p.name
      FROM sidewave_reports r JOIN sidewave_profiles p ON p.user_id=r.subject WHERE r.status='open'
      ${prior("r.id")} ORDER BY r.id DESC LIMIT 51`.execute(tx)).rows;
    break;
  }
 }
 output.more=rows.length>50;
 output.rows=rows.slice(0,50);
 return output;
}

export function handle(request:Request){
 return sharedRequest(request,user=>{
   const params=new URL(request.url).searchParams;
   const result=schema.safeParse(Object.fromEntries(params));
   if(!result.success||params.size!==new Set(params.keys()).size)throw bad();
   const mark=cursor(user);
   return db.transaction().setIsolationLevel("repeatable read").execute(tx=>read(tx,user,result.data)).then(data=>({...data,cursor:mark}));
 });
}
