import {sql,type Transaction} from "kysely";
import type {DB} from "../../helpers/schema";
import {db} from "../../helpers/db";
import {sharedRequest,SharedFailure} from "../../helpers/sharedSession";
import {schema,type SharedAction,type OutputType} from "./shared_POST.schema";

type Tx=Transaction<DB>;
const unavailable=()=>new SharedFailure(404,"This shared playlist is no longer available.");
const badInvite=()=>new SharedFailure(410,"That code is invalid, expired or already used.");
const forbidden=()=>new SharedFailure(403,"You don’t have permission to do that.");
async function digest(code:string){
  const bytes=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(code));
  return Array.from(new Uint8Array(bytes),n=>n.toString(16).padStart(2,"0")).join("");
}

async function replaceTracks(tx:Tx,id:string,ids:string[]){
  if(ids.length){
    // Allow an existing unavailable entry to keep its place, but never add one.
    const valid=await sql`SELECT t.id FROM sidewave_tracks t WHERE t.id IN (${sql.join(ids)})
      AND (t.published OR EXISTS (SELECT 1 FROM sidewave_playlist_items i
        WHERE i.playlist_id=${id} AND i.track_id=t.id)) FOR SHARE`.execute(tx);
    if(valid.rows.length!==ids.length)throw new SharedFailure(422,"A selected track is unavailable.");
  }
  await sql`DELETE FROM sidewave_playlist_items WHERE playlist_id=${id}`.execute(tx);
  if(ids.length)await sql`INSERT INTO sidewave_playlist_items(playlist_id,track_id,position)
    VALUES ${sql.join(ids.map((track,index)=>sql`(${id},${track},${index})`))}`.execute(tx);
}

async function write(tx:Tx,user:number,input:SharedAction):Promise<OutputType>{
  if(input.action==="create"){
    const created=await sql<{id:string}>`INSERT INTO sidewave_shared_playlists(owner_id,name)
      VALUES(${user},${input.name}) RETURNING id`.execute(tx);
    const id=created.rows[0].id;
    await replaceTracks(tx,id,input.releaseIds);
    return {id,revision:1};
  }
  // Always lock the parent first. Invite claims, member changes and edits
  // serialize in the same order, including between different API processes.
  const hash=input.action==="join"?await digest(input.code):null;
  const id=input.action!=="join"?input.id:
    (await sql<{id:string}>`SELECT playlist_id AS id FROM sidewave_playlist_invites
      WHERE digest=${hash} AND expires_at>now()`.execute(tx)).rows[0]?.id;
  if(!id)throw badInvite();
  const p=(await sql<{owner:number,revision:number}>`SELECT owner_id AS owner,revision
    FROM sidewave_shared_playlists WHERE id=${id} FOR UPDATE`.execute(tx)).rows[0];
  if(!p)throw input.action==="join"?badInvite():unavailable();
  const owner=p.owner===user;
  const role=owner?"owner":(await sql<{role:string}>`SELECT role FROM sidewave_playlist_members
    WHERE playlist_id=${id} AND user_id=${user}`.execute(tx)).rows[0]?.role;
  const result:OutputType={id,revision:p.revision+1};
  if(input.action==="join"){
    if(role)throw new SharedFailure(409,"You already belong to this playlist.");
    const claim=await sql<{role:string}>`DELETE FROM sidewave_playlist_invites
      WHERE digest=${hash} AND playlist_id=${id} AND expires_at>clock_timestamp() RETURNING role`.execute(tx);
    if(!claim.rows.length)throw badInvite();
    await sql`DELETE FROM sidewave_friend_invites WHERE playlist=${id} AND recipient=${user}`.execute(tx);
    await sql`INSERT INTO sidewave_playlist_members(playlist_id,user_id,role)
      VALUES(${id},${user},${claim.rows[0].role})`.execute(tx);
  }else{
    if(!role)throw unavailable();
    if(input.action==="leave"?owner:!owner&&!(input.action==="edit"&&role==="editor"))throw forbidden();
    if(p.revision!==input.revision)throw new SharedFailure(409,"Someone changed this playlist. Review the latest version and try again.");
    switch(input.action){
      case "edit":
        await replaceTracks(tx,id,input.releaseIds);
        await sql`UPDATE sidewave_shared_playlists SET name=${input.name} WHERE id=${id}`.execute(tx);
        break;
      case "invite":{
        const code=crypto.randomUUID();
        await sql`DELETE FROM sidewave_playlist_invites WHERE playlist_id=${id} AND expires_at<=now()`.execute(tx);
        const count=await sql<{total:number}>`SELECT count(*)::int AS total FROM sidewave_playlist_invites
          WHERE playlist_id=${id}`.execute(tx);
        if(count.rows[0].total>=20)throw new SharedFailure(429,"Cancel an invitation before creating another.");
        const created=await sql<{expires:Date}>`INSERT INTO sidewave_playlist_invites(playlist_id,digest,role)
          VALUES(${id},${await digest(code)},${input.role}) RETURNING expires_at AS expires`.execute(tx);
        result.code=code;
        result.expires=new Date(created.rows[0].expires).toISOString();
        break;
      }
      case "revoke":{
        const removed=await sql`DELETE FROM sidewave_playlist_invites
          WHERE id=${input.inviteId} AND playlist_id=${id} RETURNING id`.execute(tx);
        if(!removed.rows.length)throw new SharedFailure(404,"Invitation unavailable.");
        break;
      }
      case "role":
      case "remove":
      case "leave":{
        const target=input.action==="leave"?user:input.member;
        if(target===p.owner)throw forbidden();
        const change=input.action==="role"
          ? sql`UPDATE sidewave_playlist_members SET role=${input.role}`
          : sql`DELETE FROM sidewave_playlist_members`;
        const updated=await sql`${change} WHERE playlist_id=${id} AND user_id=${target} RETURNING user_id`.execute(tx);
        if(!updated.rows.length)throw new SharedFailure(404,"Member unavailable.");
        break;
      }
      case "delete":
        await sql`DELETE FROM sidewave_shared_playlists WHERE id=${id}`.execute(tx);
        return result;
    }
  }
  await sql`UPDATE sidewave_shared_playlists SET revision=revision+1,updated_at=now() WHERE id=${id}`.execute(tx);
  return result;
}

export function handle(request:Request){
  return sharedRequest(request,async user=>{
    if(request.headers.get("content-type")?.split(";")[0].trim().toLowerCase()!=="application/json")
      throw new SharedFailure(415,"Expected JSON.");
    const body=await request.text();
    if(body.length>16000)throw new SharedFailure(413,"Playlist request too large.");
    let raw:unknown;
    try{raw=JSON.parse(body);}catch{throw new SharedFailure(400,"Invalid JSON.");}
    const input=schema.safeParse(raw);
    if(!input.success)throw new SharedFailure(400,"Check the playlist name, tracks or invitation code.");
    return db.transaction().execute(tx=>write(tx,user,input.data));
  });
}
