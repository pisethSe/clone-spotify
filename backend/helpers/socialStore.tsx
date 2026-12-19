import {sql,type Transaction} from "kysely";
import type {DB} from "./schema";
import {SharedFailure as Failure} from "./sharedSession";
import type {Person,Self} from "../endpoints/account/social_GET.schema";

export type Tx=Transaction<DB>;
export const missing=()=>new Failure(404,"This listener or item is unavailable.");
export const denied=()=>new Failure(403,"You don’t have permission to do that.");
export const conflicted=()=>new Failure(409,"Something changed. Refresh and try again.");
export const visible=(user:number,other:ReturnType<typeof sql.ref>)=>sql`
 NOT EXISTS (SELECT 1 FROM sidewave_blocks b WHERE (b.actor=${user} AND b.target=${other})
    OR (b.target=${user} AND b.actor=${other}))`;
export const publicTo=(user:number)=>sql`(p.user_id=${user} OR NOT p.private OR COALESCE(f.accepted,false))`;
export const follows=(user:number)=>sql`LEFT JOIN sidewave_follows f ON f.follower=${user} AND f.target=p.user_id
  LEFT JOIN sidewave_follows g ON g.follower=p.user_id AND g.target=${user}`;
export const identity=sql`p.user_id AS id,p.name,p.handle`;
export const connection=sql`CASE WHEN f.accepted THEN 'following' WHEN f.accepted=false THEN 'pending' ELSE 'none' END AS relation,
 coalesce(g.accepted,false) AS "followsYou"`;
export async function self(tx:Tx,user:number){
 return (await sql<Self>`SELECT ${identity},p.bio,p.private,p.listed,p.messages,p.alerts,p.revision,
   (u.role='admin') AS admin FROM sidewave_profiles p JOIN users u ON u.id=p.user_id WHERE p.user_id=${user}`.execute(tx)).rows[0];
}
export async function person(tx:Tx,user:number,other:number){
 const card=(await sql<Person>`SELECT ${identity},p.private,${connection},
    CASE WHEN ${publicTo(user)} THEN p.bio END AS bio,
    CASE WHEN ${publicTo(user)} THEN (SELECT count(*)::int FROM sidewave_follows t WHERE t.target=p.user_id AND t.accepted AND ${visible(user,sql.ref("t.follower"))}) END AS followers,
    CASE WHEN ${publicTo(user)} THEN (SELECT count(*)::int FROM sidewave_follows t WHERE t.follower=p.user_id AND t.accepted AND ${visible(user,sql.ref("t.target"))}) END AS following,
    (p.user_id<>${user} AND me.messages<>'none' AND p.messages<>'none'
     AND ((p.messages='everyone' AND me.messages='everyone') OR (coalesce(f.accepted,false) AND coalesce(g.accepted,false)))) AS "canMessage"
   FROM sidewave_profiles p JOIN sidewave_profiles me ON me.user_id=${user}
   ${follows(user)}
   WHERE p.user_id=${other} AND ${visible(user,sql.ref("p.user_id"))}`.execute(tx)).rows[0];
 if(!card)throw missing();
 return card;
}
export async function alert(tx:Tx,recipient:number,actor:number,kind:string,ref?:number,episode?:string,
 category=kind==="like"||kind==="reply"?"discussion":"social"){
 if(recipient===actor)return;
 await sql`WITH created AS (
   INSERT INTO sidewave_alerts(recipient,actor,kind,ref,episode,category)
   SELECT user_id,${actor},${kind},${ref??null},${episode??null},${category} FROM sidewave_profiles
   WHERE user_id=${recipient} AND alerts AND NOT (${category}=ANY(muted_categories)) RETURNING id
 ) INSERT INTO sidewave_push_outbox(alert,session_id)
   SELECT c.id,p.session_id FROM created c CROSS JOIN sidewave_push p JOIN sessions s ON s.id=p.session_id
   WHERE s.user_id=${recipient} AND s.expires_at>now()`.execute(tx);
}
