import test,{after} from "node:test";
import assert from "node:assert/strict";
import { randomBytes,randomUUID } from "node:crypto";
import superjson from "superjson";

process.env.SIDEWAVE_DATA="memory://";
process.env.JWT_SECRET=randomBytes(48).toString("hex");
const {resolveApi}=await import("../routes");
const {db}=await import("../helpers/db");
after(()=>db.destroy());

function listener(){
  let cookie="";
  const call=async(path:string,data?:unknown,account?:number)=>{
    const headers=new Headers({"Content-Type":"application/json"});
    if(cookie)headers.set("cookie",cookie);
    if(account)headers.set("X-Sidewave-Account",String(account));
    const body=data===undefined?undefined:path.startsWith("auth/")?superjson.stringify(data):JSON.stringify(data);
    const response=await resolveApi(new Request("http://localhost/_api/"+path,{method:body?"POST":"GET",headers,body}));
    if(response.headers.has("set-cookie"))cookie=response.headers.get("set-cookie")!.split(";")[0];
    const text=await response.text();
    return {status:response.status,value:(path.startsWith("auth/")?superjson.parse(text):JSON.parse(text)) as any};
  };
  return call;
}
const library="account/library";
const base={profile:{name:"River",complete:true,reduceMotion:false,artists:["Nova Lane"],podcasts:["Deep Cut"]},saved:["violet-skies"],playlists:[{id:"p-1",name:"Travel",releaseIds:["blue-hour","glass-hours"]}]};
const extended={...base,goal:7,savedEvents:["nova-echo"],savedEpisodes:["deep-cut/the-sound-of-an-empty-room"],history:[{releaseId:"glass-hours",playedAt:new Date().toISOString()}],ratings:{"deep-cut":4}};
const identity=()=>({displayName:"Local fixture",email:randomUUID()+"@example.test",password:randomBytes(20).toString("hex")});
async function register(){
  const profile=identity();
  const call=listener();
  const res=await call("auth/register_with_password",profile);
  assert.equal(res.status,200);
  return {call,profile,id:res.value.user.id};
}

test("requires a signed-in listener",async()=>{
 const call=listener();
 assert.equal((await call(library)).status,401);
 assert.equal((await call(library,{data:base,revision:0})).status,401);
 assert.equal((await call("account/feedback",{})).status,401);
});
test("restores the same ordered collection from a second device after logout",async()=>{
 const {call,profile,id}=await register();
 assert.equal((await call("auth/session")).value.user.id,id);
 assert.deepEqual((await call(library)).value,{revision:0,data:null});
 assert.equal((await call(library,{data:extended,revision:0})).value.revision,1);
 assert.equal((await call("auth/logout",{})).status,200);
 assert.equal((await call(library)).status,401);
 const second=listener();
 assert.equal((await second("auth/login_with_password",profile)).status,200);
 assert.deepEqual((await second(library)).value,{revision:1,data:extended});
});
test("one of two edits wins, stale changes cannot overwrite it, legacy clients retain extended fields",async()=>{
 const {call}=await register();
 const write=(revision:number,data:unknown)=>call(library,{revision,data});
 assert.equal((await write(0,extended)).status,200);
 assert.equal((await write(0,base)).status,409);
 const results=await Promise.all([write(1,base),write(1,base)]);
 assert.deepEqual(results.map(x=>x.status).sort(),[200,409]);
 assert.deepEqual((await call(library)).value,{revision:2,data:extended});
 assert.equal((await write(2,{...extended,playlists:[]})).status,200);
 assert.deepEqual((await call(library)).value.data.playlists,[]);
});
test("accounts remain separate even when a browser tab changes account",async()=>{
 const a=await register(),b=await register();
 await a.call(library,{data:base,revision:0});
 assert.equal((await b.call(library,undefined,a.id)).status,403);
 assert.equal((await b.call(library,{revision:0,data:base},a.id)).status,403);
 assert.deepEqual((await b.call(library)).value,{revision:0,data:null});
});
test("rejects invalid data without changing the revision",async()=>{
 const {call}=await register();
 for(const change of [{goal:-1},{ratings:{"deep-cut":6}},{savedEpisodes:["incorrect"]},{history:[{releaseId:"a",playedAt:"invalid"}]},{playlists:[...base.playlists,...base.playlists]}]){
   assert.equal((await call(library,{data:{...base,...change},revision:0})).status,400);
 }
 assert.equal((await call(library,{data:base,revision:0,userId:7})).status,400);
 assert.equal((await call(library,{data:base,revision:0,extra:" ".repeat(97000)})).status,413);
 assert.equal((await call(library)).value.revision,0);
});
test("feedback receipt survives retry, resists duplicate IDs and is scoped to its owner",async()=>{
 const a=await register(),b=await register();
 const body={category:"Search",message:"Please include concert halls.",requestId:randomUUID()};
 const submit=(updates={})=>a.call("account/feedback",{...body,...updates});
 const first=await submit();
 assert.equal(first.status,201);
 assert.ok(first.value.id);
 assert.deepEqual((await submit()).value,first.value);
 assert.equal((await submit({message:"Different"})).status,409);
 assert.equal((await submit({category:"Invalid"})).status,400);
 assert.equal((await submit({message:"  "})).status,400);
 assert.equal((await submit({message:"a".repeat(1001)})).status,400);
 assert.notEqual((await b.call("account/feedback",body)).value.id,first.value.id);
 const rows=await db.selectFrom("sidewaveFeedback").select("id").where("userId","=",a.id).execute();
 assert.deepEqual(rows,[first.value]);
});

test("published catalog is ordered and paginates without duplicates",async()=>{
 const call=listener();
 const first=await call("catalog?limit=3");
 assert.equal(first.status,200);
 assert.equal(first.value.items[0].artist,"Nova Lane");
 assert.equal(first.value.items[0].kind,"Single");
 assert.equal(first.value.items[0].albumId,"violet-skies");
 assert.equal(first.value.nextOffset,3);
 const next=(await call("catalog?offset=3&limit=5")).value;
 assert.equal(next.nextOffset,8);
 const rest=(await call("catalog?offset=8&limit=16")).value;
 assert.equal(rest.nextOffset,24);
 const all=[...first.value.items,...next.items,...rest.items];
 assert.equal(all.length,24);
 assert.equal(new Set(all.map(r=>r.id)).size,24);
 for(const r of all)assert.ok(r.durationMs>0&&r.audio.startsWith("/_cdn/static/"));
 const more=(await call("catalog?offset=24&limit=50")).value;
 assert.equal(more.nextOffset,74);
 const last=(await call("catalog?offset=74&limit=50")).value;
 assert.equal(last.nextOffset,null);
 const songs=[...more.items,...last.items];
 assert.equal(songs.length,60);
 assert.equal(new Set([...all,...songs].map(r=>r.id)).size,84);
 assert.equal(new Set(songs.map(r=>r.artist)).size,12);
 for(const r of songs){
   assert.equal(r.audio,r.id.replace("apple-","apple:"));
   assert.ok(r.durationMs>=29000&&r.durationMs<31000);
   assert.equal(r.preview,undefined);
 }
});

test("music previews are searchable by artist and song",async()=>{
 const call=listener();
 for(const [artist,count] of [["the-weeknd",11],["justin-bieber",9],["cigarettes-after-sex",9]]){
   assert.equal((await call("catalog?artist="+artist)).value.items.length,count);
 }
 const starboy=(await call("catalog?q=starboy+the+weekend")).value.items;
 assert.ok(starboy.some((r:{title:string})=>r.title==="Starboy (feat. Daft Punk)"));
 assert.ok(starboy.every((r:{artist:string})=>r.artist==="The Weeknd"));
 for(const q of ["sorry+bieber","apocalypse+cigarettes"]){
   assert.equal((await call("catalog?q="+q)).value.items.length,1);
 }
});

test("catalog filters match titles, artists, albums and genres including accents",async()=>{
 const call=listener();
 for(const filter of ["q=mare+SOL","q=soft+tid","genre=R%26B","track=soft-tides","album=soft-tides","artist=mare-sol"]){
   const result=await call("catalog?"+filter);
   const exact=["q=soft+tid","track=soft-tides","album=soft-tides"].includes(filter);
   assert.deepEqual(result.value.items.map((r:{id:string})=>r.id),exact?["soft-tides"]:["soft-tides","april-sun","driftwood"]);
 }
 for(const query of ["limit=0","limit=51","offset=-1","genre=hip&genre=pop","x=1"]){
   assert.equal((await call("catalog?"+query)).status,400);
 }
 assert.deepEqual((await call("catalog?q=%25")).value.items,[]);
});

test("withdrawn releases are not listed",async()=>{
 const call=listener();
 await db.updateTable("sidewaveTracks").set({published:false}).where("id","=","night-service").execute();
 try{
   assert.deepEqual((await call("catalog?track=night-service")).value.items,[]);
 }finally{
   await db.updateTable("sidewaveTracks").set({published:true}).where("id","=","night-service").execute();
 }
});

test("queue and playback survive account refresh, clear on request and validate limits",async()=>{
 const {call}=await register();
 const queueOrder=["blue-hour","glass-hours"];
 const playback={releaseId:"blue-hour",positionMs:3210};
 const write=(revision:number,data:unknown)=>call(library,{revision,data});
 assert.equal((await write(0,{...base,queueOrder,playback})).status,200);
 assert.deepEqual((await call(library)).value.data.playback,playback);
 assert.equal((await write(1,base)).status,200);
 assert.deepEqual((await call(library)).value.data.queueOrder,queueOrder);
 assert.equal((await write(2,{...base,queueOrder:["blue-hour","blue-hour"]})).status,400);
 assert.equal((await write(2,{...base,playback:{...playback,positionMs:-10}})).status,400);
 assert.equal((await write(2,{...base,playback:null})).status,200);
 assert.equal((await call(library)).value.data.playback,null);
});

test("HTTP audio supports full, partial, suffix, unsatisfiable and unavailable requests",async()=>{
 const {media}=await import("../media");
 const {createServer}=await import("node:http");
 const server=createServer((req,res)=>void media(req.url!,req,res));
 await new Promise<void>(r=>server.listen(0,"127.0.0.1",r));
 try{
   const address=server.address();
   assert.ok(address&&typeof address==="object");
   const origin="http://127.0.0.1:"+address.port;
   const entries=(await listener()("catalog")).value.items;
   for(const track of entries){
     const url=origin+track.audio;
     const entire=await fetch(url);
     assert.equal(entire.headers.get("Content-Type"),"audio/mpeg");
     const data=Buffer.from(await entire.arrayBuffer());
     assert.ok(data.length>2000);
     const head=await fetch(url,{method:"HEAD"});
     assert.equal(head.headers.get("content-length"),String(data.length));
     const chunk=await fetch(url,{headers:{Range:"bytes=100-299"}});
     assert.equal(chunk.status,206);
     assert.equal(chunk.headers.get("Content-Range"),"bytes 100-299/"+data.length);
     assert.deepEqual(Buffer.from(await chunk.arrayBuffer()),data.subarray(100,300));
     const tail=await fetch(url,{headers:{Range:"bytes=-40"}});
     assert.deepEqual(Buffer.from(await tail.arrayBuffer()),data.subarray(-40));
     assert.equal((await fetch(url,{headers:{Range:"bytes=9000000-"}})).status,416);
   }
   assert.equal((await fetch(origin+"/_cdn/static/absent.mp3")).status,404);
 }finally{server.close();}
});

const shared="account/shared";
type Client=ReturnType<typeof listener>;
const view=async(c:Client,id:string)=>(await c(shared+"?id="+id)).value.playlists[0];
async function newMix(c:Client){
  const reply=await c(shared,{action:"create",name:"Weekend",releaseIds:["glass-hours","blue-hour"]});
  assert.equal(reply.status,200);
  return reply.value as {id:string,revision:number};
}
async function grant(c:Client,mix:{id:string,revision:number},guest:Client,role="editor"){
  const invite=await c(shared,{...mix,action:"invite",role});
  assert.equal(invite.status,200);
  const joined=await guest(shared,{action:"join",code:invite.value.code});
  assert.equal(joined.status,200);
  return joined.value as {id:string,revision:number};
}

test("shared playlists require a session and never expose personal library data",async()=>{
  assert.equal((await listener()(shared)).status,401);
  const a=await register(),b=await register();
  await a.call(library,{data:base,revision:0});
  const mix=await newMix(a.call);
  assert.equal((await b.call(shared+"?id="+mix.id)).status,404);
  assert.equal((await b.call(shared,{...mix,action:"delete"})).status,404);
  assert.equal((await a.call(shared,undefined,b.id)).status,403);
  assert.equal((await a.call(shared,{...mix,action:"delete"},b.id)).status,403);
  assert.deepEqual((await b.call(shared)).value.playlists,[]);
  const item=await view(a.call,mix.id);
  assert.equal(item.role,"owner");
  assert.deepEqual(item.releaseIds,["glass-hours","blue-hour"]);
  assert.equal(item.members[0].email,undefined);
  assert.deepEqual((await a.call(library)).value.data,base);
});

test("only one concurrent claim succeeds and invite codes are never listed",async()=>{
  const a=await register(),b=await register(),c=await register();
  const mix=await newMix(a.call);
  const {value}=await a.call(shared,{...mix,action:"invite",role:"viewer"});
  const intent={action:"join",code:value.code};
  const item=await view(a.call,mix.id);
  assert.equal(item.invites.length,1);
  assert.equal(JSON.stringify(item).includes(value.code),false);
  assert.equal((await a.call(shared,intent)).status,409);
  const results=await Promise.all([b.call(shared,intent),c.call(shared,intent)]);
  assert.deepEqual(results.map(r=>r.status).sort(),[200,410]);
  const guest=results[0].status===200?b:c;
  assert.equal((await view(guest.call,mix.id)).role,"viewer");
  const actual=await view(a.call,mix.id);
  assert.equal(actual.invites.length,0);
  assert.equal(actual.members.length,2);
});

test("owner can cancel invitations and an expired code cannot be redeemed",async()=>{
  const {sql}=await import("kysely");
  const a=await register(),b=await register();
  const mix=await newMix(a.call);
  const first=(await a.call(shared,{action:"invite",...mix,role:"viewer"})).value;
  const item=await view(a.call,mix.id);
  const revoked=await a.call(shared,{action:"revoke",id:mix.id,revision:first.revision,inviteId:item.invites[0].id});
  assert.equal(revoked.status,200);
  assert.equal((await b.call(shared,{action:"join",code:first.code})).status,410);
  const second=(await a.call(shared,{...revoked.value,action:"invite",role:"editor"})).value;
  await sql`UPDATE sidewave_playlist_invites SET expires_at=now()-interval '1 minute'
    WHERE playlist_id=${mix.id}`.execute(db);
  assert.equal((await b.call(shared,{action:"join",code:second.code})).status,410);
  assert.deepEqual((await view(a.call,mix.id)).invites,[]);
});

test("viewer restrictions, promotion, demotion and revocation are enforced server-side",async()=>{
  const a=await register(),b=await register();
  const mix=await newMix(a.call);
  let state=await grant(a.call,mix,b.call,"viewer");
  const edit={action:"edit",name:"Rain",releaseIds:["soft-tides"]};
  assert.equal((await b.call(shared,{...state,...edit})).status,403);
  for(const action of [{action:"role",member:b.id,role:"editor"},{action:"remove",member:a.id},{action:"invite",role:"viewer"},{action:"delete"}]){
    assert.equal((await b.call(shared,{...state,...action})).status,403);
  }
  assert.equal((await a.call(shared,{...state,action:"leave"})).status,403);
  state=(await a.call(shared,{...state,action:"role",role:"editor",member:b.id})).value;
  assert.equal((await b.call(shared,{...state,action:"invite",role:"viewer"})).status,403);
  const saved=await b.call(shared,{...state,...edit});
  assert.equal(saved.status,200);
  assert.equal((await view(a.call,mix.id)).name,"Rain");
  state=(await a.call(shared,{...saved.value,action:"role",member:b.id,role:"viewer"})).value;
  assert.equal((await b.call(shared,{...state,...edit})).status,403);
  assert.equal((await a.call(shared,{...state,action:"remove",member:b.id})).status,200);
  assert.equal((await b.call(shared+"?id="+mix.id)).status,404);
  assert.equal((await b.call(shared,{...state,...edit})).status,404);
});

test("concurrent ordered edits preserve the winning revision and allow reload then retry",async()=>{
  const a=await register(),b=await register();
  const state=await grant(a.call,await newMix(a.call),b.call);
  const choices=[["blue-hour","glass-hours"],["soft-tides","open-window","blue-hour"]];
  const results=await Promise.all([a,b].map((u,i)=>u.call(shared,{...state,action:"edit",name:"Set "+i,releaseIds:choices[i]})));
  assert.deepEqual(results.map(r=>r.status).sort(),[200,409]);
  const updated=await view(b.call,state.id);
  assert.deepEqual(updated.releaseIds,choices[results.findIndex(r=>r.status===200)]);
  assert.equal(updated.revision,state.revision+1);
  assert.equal((await b.call(shared,{...state,revision:updated.revision,action:"edit",name:"Final",releaseIds:[]})).status,200);
  assert.deepEqual((await view(a.call,state.id)).releaseIds,[]);
});

test("invalid and unavailable tracks roll back without partial changes",async()=>{
  const a=await register(),mix=await newMix(a.call);
  const edit={...mix,action:"edit",name:"Bad",releaseIds:["no-such-song"]};
  assert.equal((await a.call(shared,edit)).status,422);
  assert.equal((await a.call(shared,{action:"create",name:"Bad",releaseIds:edit.releaseIds})).status,422);
  for(const change of [{name:" "},{releaseIds:["blue-hour","blue-hour"]},{revision:0},{userId:1},{name:"x".repeat(61)}]){
    assert.equal((await a.call(shared,{...edit,...change})).status,400);
  }
  const list=(await a.call(shared)).value.playlists;
  assert.equal(list.length,1);
  assert.equal(list[0].revision,1);
  assert.deepEqual(list[0].releaseIds,["glass-hours","blue-hour"]);
});

test("leaving and deleting remove access and invalidate outstanding invitations",async()=>{
  const a=await register(),b=await register();
  let state=await grant(a.call,await newMix(a.call),b.call);
  const left=await b.call(shared,{...state,action:"leave"});
  assert.equal(left.status,200);
  assert.equal((await b.call(shared+"?id="+state.id)).status,404);
  const pending=(await a.call(shared,{...left.value,action:"invite",role:"editor"})).value;
  assert.equal((await a.call(shared,{action:"delete",id:state.id,revision:pending.revision})).status,200);
  assert.equal((await b.call(shared,{action:"join",code:pending.code})).status,410);
  assert.equal((await a.call(shared+"?id="+state.id)).status,404);
});

const social="account/social";
const episode="deep-cut/the-sound-of-an-empty-room";
async function community(handle:string,settings={}){
 const profile={action:"profile",handle,name:handle,revision:0,bio:"Jazz nights",listed:false,private:true,messages:"mutual",alerts:true,...settings};
 const u=await register();
 const r=await u.call(social,profile);
 assert.equal(r.status,200);
 return {...u,settings:profile,
   get:async(view:string,params="")=>{
     const r=await u.call(social+"?view="+view+params);
     assert.equal(r.status,200,view+" "+JSON.stringify(r.value.error));
     return r.value;
   },
   post:async(action:string,params={},status=200)=>{
     const r=await u.call(social,{...params,action});
     assert.equal(r.status,status,action+" "+JSON.stringify(r.value.error));
     return r.value;
   }};
}
test("community is opt-in with unique normalized handles and versioned settings",async()=>{
 assert.equal((await listener()(social+"?view=inbox")).status,401);
 const raw=await register();
 assert.equal((await raw.call(social+"?view=inbox")).value.me,null);
 const a=await community("river_15");
 assert.equal((await a.get("settings")).me.handle,"river_15");
 assert.equal((await raw.call(social,{...a.settings,handle:"RIVER_15"})).status,409);
 assert.equal((await raw.call(social,{...a.settings,handle:"a b"})).status,400);
 assert.equal((await a.call(social+"?view=inbox",undefined,raw.id)).status,403);
 assert.equal((await raw.call(social,{action:"follow",who:a.id})).status,403);
 assert.equal((await a.call(social,{...a.settings,revision:1,bio:"New"})).status,200);
 assert.equal((await a.call(social,{...a.settings,revision:1})).status,409);
 assert.equal((await a.get("settings")).me.bio,"New");
});
test("hidden profiles, approval and follower removal respect privacy",async()=>{
 const a=await community("juniper"),b=await community("hazel");
 assert.equal((await a.get("people","&q=haz")).rows.length,0);
 const found=(await a.get("people","&q=%40hazel")).rows[0];
 assert.equal(found.id,b.id);assert.equal(found.email,undefined);assert.equal(found.bio,undefined);
 const read=async()=>(await a.get("person","&who="+b.id)).person;
 assert.equal((await read()).bio,null);
 await a.post("follow",{who:b.id});await a.post("follow",{who:b.id});
 assert.equal((await read()).relation,"pending");
 assert.equal((await b.get("people","&mode=requests")).rows.length,1);
 assert.equal((await b.get("notifications")).rows.length,1);
 await b.post("decline",{who:a.id});assert.equal((await read()).relation,"none");
 await a.post("follow",{who:b.id});await b.post("approve",{who:a.id});
 assert.equal((await read()).bio,"Jazz nights");
 assert.equal((await b.get("people","&mode=followers")).rows[0].id,a.id);
 assert.equal((await a.get("people","&mode=following")).rows[0].id,b.id);
 await b.post("remove",{who:a.id});assert.equal((await read()).bio,null);
 await a.post("follow",{who:a.id},404);
});
test("mutual consent, private messages, safe retries and scoped read markers",async()=>{
 const a=await community("iris",{private:false}),b=await community("robin",{private:false}),c=await community("drew");
 const send={who:b.id,nonce:randomUUID(),body:"Listen to this"};
 await a.post("message",send,403);
 await a.post("follow",{who:b.id});
 await a.post("message",send,403);
 await b.post("follow",{who:a.id});
 const [one,two]=await Promise.all([a.post("message",send),a.post("message",send)]);
 assert.equal(one.id,two.id);
 await a.post("message",{...send,body:"Other"},409);
 assert.equal((await c.get("chat","&who="+a.id)).rows.length,0);
 assert.equal((await b.get("inbox")).rows[0].unread,1);
 const chat=await b.get("chat","&who="+a.id);
 assert.equal(chat.rows.length,1);assert.equal(chat.rows[0].body,send.body);
 const next=await a.post("message",{...send,nonce:randomUUID(),body:"Second"});
 await b.post("read",{who:a.id,through:one.id});
 assert.equal((await b.get("inbox")).rows[0].unread,1);
 assert.equal((await b.get("chat","&who="+a.id+"&before="+next.id)).rows.length,1);
 await b.post("read",{who:a.id,through:next.id});
 assert.equal((await b.get("inbox")).rows[0].unread,0);
 await b.post("profile",{...b.settings,revision:1,messages:"none"});
 await a.post("message",{...send,nonce:randomUUID()},403);
});
test("episode comments, replies, likes, deletion and notification privacy",async()=>{
 const a=await community("luna"),b=await community("haley");
 const write={body:"Great episode",nonce:randomUUID(),episode};
 const root=await a.post("comment",write);
 assert.equal((await a.post("comment",write)).id,root.id);
 await b.post("comment",{...write,episode:"missing"},400);
 await b.post("comment",{...write,episode:"deep-cut/a-chorus-on-the-last-train",parent:root.id},404);
 const reply=await b.post("comment",{...write,body:"Indeed",parent:root.id});
 await b.post("like",{ref:root.id,value:true});await b.post("like",{ref:root.id,value:true});
 const listing=async()=>(await b.get("comments","&episode="+episode)).rows;
 const before=await listing();
 assert.equal(before[0].quote,write.body);assert.equal(before[1].likes,1);
 const alerts=await a.get("notifications");
 assert.equal(alerts.unread,2);
 await a.post("seen",{through:alerts.rows[0].id});
 assert.equal((await a.get("notifications")).unread,0);
 await b.post("delete",{ref:root.id},404);
 await a.post("delete",{ref:root.id});
 assert.equal((await listing())[0].quote,null);
 await b.post("like",{ref:root.id,value:true},404);
 await b.post("delete",{ref:reply.id});
});
test("blocks remove both follow edges and prevent contact and discussion leakage",async()=>{
 const a=await community("eden",{private:false,listed:true,messages:"everyone"});
 const b=await community("vincent",{private:false,listed:true,messages:"everyone"});
 await a.post("follow",{who:b.id});await b.post("follow",{who:a.id});
 const msg={who:b.id,nonce:randomUUID(),body:"Hello"};
 await a.post("message",msg);
 const comment=await a.post("comment",{episode,nonce:randomUUID(),body:"New root"});
 await b.post("block",{who:a.id});
 for(const [x,y] of [[a,b],[b,a]]){
  assert.equal((await x.get("people","&q="+y.settings.handle)).rows.length,0);
  assert.equal((await x.call(social+"?view=chat&who="+y.id)).status,404);
  assert.equal((await x.get("inbox")).rows.length,0);
  assert.equal((await x.get("notifications")).unread,0);
  await x.post("follow",{who:y.id},404);
  await x.post("message",{...msg,who:y.id,nonce:randomUUID()},404);
 }
 assert.equal((await b.get("comments","&episode="+episode)).rows.some((v:any)=>v.id===comment.id),false);
 await b.post("like",{ref:comment.id,value:true},404);
 assert.equal((await b.get("people","&mode=blocked")).rows[0].id,a.id);
 await b.post("unblock",{who:a.id});
 assert.equal((await b.get("person","&who="+a.id)).person.relation,"none");
});
test("only recipients can report messages and administrators can moderate reported comments",async()=>{
 const admin=await community("moderator"),a=await community("clem",{messages:"everyone"}),b=await community("lew",{messages:"everyone"});
 await db.updateTable("users").set({role:"admin"}).where("id","=",admin.id).execute();
 const msg=await a.post("message",{who:b.id,nonce:randomUUID(),body:"test text"});
 const report={reason:"Spam",kind:"message",ref:msg.id};
 await admin.post("report",report,404);await b.post("report",report);await b.post("report",report);
 const post=await a.post("comment",{episode,nonce:randomUUID(),body:"review this"});
 await b.post("report",{...report,kind:"comment",ref:post.id});
 await b.post("report",{...report,kind:"profile",ref:a.id});
 assert.equal((await a.call(social+"?view=moderation")).status,403);
 const reports=(await admin.get("moderation")).rows;
 assert.equal(reports.length,3);
 const item=reports.find((v:any)=>v.kind==="comment");
 const decision={ref:item.id,status:"removed"};
 await b.post("review",decision,403);
 await admin.post("review",decision);await admin.post("review",decision,409);
 assert.equal((await b.get("comments","&episode="+episode)).rows.some((v:any)=>v.id===post.id),false);
 assert.equal((await admin.get("moderation")).rows.length,2);
});
test("muted activity still leaves follow requests available",async()=>{
 const a=await community("frank",{alerts:false}),b=await community("orla");
 await b.post("follow",{who:a.id});
 const data=await a.get("notifications");
 assert.equal(data.unread,0);assert.equal(data.requests,1);
 await b.post("unfollow",{who:a.id});assert.equal((await a.get("inbox")).requests,0);
});


test("playlist queue settings round-trip and stay private across sessions",async()=>{
 const {call,profile}=await register();
 const queueOrder=["blue-hour","violet-skies","glass-hours"];
 const queueSettings={source:"playlist:p-1",title:"Travel",repeat:"all",original:[...queueOrder].reverse()};
 const write=(revision:number,change:object)=>call(library,{revision,data:{...base,...change}});
 assert.equal((await write(0,{queueOrder,queueSettings})).status,200);
 const other=await register();
 assert.equal((await other.call(library)).value.data,null);
 const second=listener();
 await second("auth/login_with_password",{email:profile.email,password:profile.password});
 assert.deepEqual((await second(library)).value.data.queueSettings,queueSettings);
 assert.equal((await write(0,{queueOrder,queueSettings})).status,409);
 assert.equal((await write(1,{})).status,200);
 assert.deepEqual((await call(library)).value.data.queueSettings,queueSettings);
 assert.equal((await write(2,{queueOrder})).status,200);
 assert.deepEqual((await call(library)).value.data.queueSettings,queueSettings);
 assert.equal((await write(3,{queueOrder:["glass-hours"]})).status,200);
 assert.equal((await call(library)).value.data.queueSettings,undefined);
});
test("mode updates reject invalid sources and mismatched shuffle sets",async()=>{
 const {call}=await register();
 const queueOrder=["blue-hour","glass-hours"];
 const defaults={source:"manual",title:"Your queue",repeat:"one"};
 for (const bad of [{repeat:"forever"},{title:""},{title:"x".repeat(161)},{source:"unknown"},
    {original:["blue-hour"]},{original:["blue-hour","blue-hour"]},{original:["blue-hour","other"]},{extra:true}]) {
   assert.equal((await call(library,{revision:0,data:{...base,queueOrder,queueSettings:{...defaults,...bad}}})).status,400);
 }
 assert.equal((await call(library,{revision:0,data:{...base,queueSettings:defaults}})).status,400);
 assert.equal((await call(library,{revision:0,data:{...base,queueOrder,queueSettings:defaults}})).status,200);
 assert.equal((await call(library,{revision:1,data:{...base,queueOrder,queueSettings:null}})).status,200);
 assert.equal((await call(library)).value.data.queueSettings,null);
});

test("daily selections and hidden picks sync privately through legacy edits",async()=>{
  const {call,profile}=await register();
  const second=listener();
  const dailyMix={day:"2026-03-21",ids:["glass-hours","blue-hour"]};
  const write=(revision:number,patch:object)=>call(library,{revision,data:{...base,...patch}});
  assert.equal((await write(0,{dailyMix,hiddenRecommendations:["violet-skies","violet-skies"]})).status,200);
  assert.equal((await write(1,{})).status,200);
  assert.equal((await second("auth/login_with_password",profile)).status,200);
  assert.deepEqual((await second(library)).value.data,{...base,dailyMix,hiddenRecommendations:["violet-skies"]});
  const other=await register();
  assert.equal((await other.call(library)).value.data,null);
  assert.equal((await write(1,{hiddenRecommendations:[]})).status,409);
  assert.equal((await write(2,{hiddenRecommendations:[],dailyMix:null})).status,200);
  assert.deepEqual((await second(library)).value.data,{...base,hiddenRecommendations:[],dailyMix:null});
});

test("invalid recommendation payloads cannot modify a listener document",async()=>{
  const {call}=await register();
  const mix={day:"2026-04-11",ids:["blue-hour"]};
  for(const input of [
    {hiddenRecommendations:[""]},{hiddenRecommendations:Array(501).fill("a")},
    {dailyMix:{...mix,day:"2026-02-31"}},{dailyMix:{...mix,ids:["a","a"]}},
    {dailyMix:{...mix,ids:[]}},{dailyMix:{...mix,ids:["a","b","c","d","e","f","g"]}},
    {dailyMix:{...mix,userId:1}},
  ]) assert.equal((await call(library,{revision:0,data:{...base,...input}})).status,400);
  assert.equal((await call(library)).value.revision,0);
});

test("trigram catalog search stays current through track, album and artist edits",async()=>{
 const call=listener();
 const search=async (q:string)=> (await call("catalog?q="+encodeURIComponent(q))).value.items.map((r:{id:string})=>r.id);
 assert.deepEqual(await search("lane pop vio"),["violet-skies"]);
 assert.deepEqual(await search("_"),[]);
 assert.deepEqual(await search("!"),["apple-1030116019","apple-1474669074"]);
 try{
   await db.updateTable("sidewaveArtists").set({name:"Café Green"}).where("id","=","nova-lane").execute();
   assert.deepEqual(await search("green cafe"),["violet-skies","neon-rain","slow-motion"]);
   assert.deepEqual(await search("nova lane"),[]);
   await db.updateTable("sidewaveAlbums").set({title:"Glass 100%_Live!"}).where("id","=","violet-skies").execute();
   assert.deepEqual(await search("%_live!"),["violet-skies"]);
   await db.updateTable("sidewaveTracks").set({title:"Soundcheck"}).where("id","=","violet-skies").execute();
   assert.deepEqual(await search("green check live"),["violet-skies"]);
   await db.updateTable("sidewaveTracks").set({published:false}).where("id","=","violet-skies").execute();
   assert.deepEqual(await search("check"),[]);
 } finally {
   await db.updateTable("sidewaveArtists").set({name:"Nova Lane"}).where("id","=","nova-lane").execute();
   await db.updateTable("sidewaveAlbums").set({title:"Violet Skies"}).where("id","=","violet-skies").execute();
   await db.updateTable("sidewaveTracks").set({title:"Violet Skies",published:true}).where("id","=","violet-skies").execute();
 }
 assert.deepEqual(await search("violet skies"),["violet-skies"]);
});

test("trends count distinct opt-ins, exclude old or withdrawn tracks, and expose only IDs",async()=>{
 const accounts=[await register(),await register(),await register(),await register()];
 const get=async()=> (await listener()("catalog/trends")).value;
 const at=new Date(Date.now()-1000).toISOString();
 const old=new Date(Date.now()-8*86400000).toISOString();
 const write=async(i:number,revision:number,enabled=true)=>{
   const picks=enabled?[{id:"soft-tides",at},{id:"open-window",at:old},{id:"unknown",at},
    ...(i<3?[{id:"blue-hour",at}]:[])]:[];
   const data={...base,searchActivity:{enabled,picks}};
   assert.equal((await accounts[i].call(library,{revision,data})).status,200);
 };
 await write(0,0); await write(1,0);
 assert.deepEqual(await get(),{ids:[]});
 await write(2,0); await write(3,0);
 assert.deepEqual(await get(),{ids:["soft-tides","blue-hour"]});
 await write(0,1,false);
 assert.deepEqual(await get(),{ids:["soft-tides"]});
 try {
   await db.updateTable("sidewaveTracks").set({published:false}).where("id","=","soft-tides").execute();
   assert.deepEqual(await get(),{ids:[]});
 }finally{
   await db.updateTable("sidewaveTracks").set({published:true}).where("id","=","soft-tides").execute();
 }
 assert.equal((await listener()("catalog/trends?q=personal")).status,400);
});

test("search signals reject arbitrary strings, duplicates, disabled contributions and future dates",async()=>{
 const {call}=await register();
 const pick={id:"blue-hour",at:new Date().toISOString()};
 for(const searchActivity of [
   {enabled:true,picks:[{...pick,query:"personal"}]},
   {enabled:true,picks:[pick,pick]},{enabled:false,picks:[pick]},
   {enabled:true,picks:[{...pick,id:"my private words"}]},
   {enabled:true,picks:[{...pick,at:"2099-01-01T00:00:00Z"}]},
   {enabled:true,picks:Array.from({length:13},(_,i)=>({...pick,id:String(i)}))},
 ]) assert.equal((await call(library,{revision:0,data:{...base,searchActivity}})).status,400);
 assert.equal((await call(library)).value.revision,0);
});

test("organization syncs between devices and survives stale and legacy writes", async () => {
  const {call, profile} = await register();
  const other = listener();
  await other("auth/login_with_password", profile);
  const organizer = { sort:"name", folders:[{id:"f", name:"Weekends"}], items:[
    { id:"p-1", pinned:true, folder:"f", cover:"soft-tides" },
    { id:"mix", rule:"recent" },
  ] };
  const data = {...base, playlists:[...base.playlists,{id:"mix",name:"On repeat",releaseIds:[]}],organizer};
  assert.equal((await call(library,{data,revision:0})).status,200);
  assert.deepEqual((await other(library)).value.data,data);
  assert.equal((await other(library,{revision:1,data:{...data,organizer:{...organizer,sort:"size"}}})).status,200);
  assert.equal((await call(library,{revision:1,data})).status,409);
  assert.equal((await call(library,{revision:2,data:base})).status,200);
  assert.deepEqual((await other(library)).value.data.organizer,{...organizer,sort:"size",items:[organizer.items[0]]});
  assert.equal((await (await register()).call(library)).value.data,null);
});

test("invalid folder, cover, rule and ownership data cannot advance a library revision", async () => {
  const {call}=await register();
  const item={id:"p-1",pinned:true};
  for (const items of [[item,item],[{id:"unknown"}],[{...item,folder:"missing"}],
    [{...item,cover:"https://example.org"}],[{...item,rule:"saved"}],[{...item,rule:"invalid"}]]) {
    const data={...base,organizer:{sort:"newest",folders:[],items}};
    assert.equal((await call(library,{revision:0,data})).status,400);
  }
  assert.equal((await call(library)).value.revision,0);
});

test("sound preferences and repeat listening events survive sync and older clients", async()=>{
 const {call,profile}=await register();
 const sound={mode:"crossfade",fade:750,bands:[-6,0,5]};
 const event={releaseId:"glass-hours",playedAt:new Date().toISOString()};
 const plays=[event,event];
 const data={...base,sound,plays};
 assert.equal((await call(library,{revision:0,data})).status,200);
 const second=listener();
 await second("auth/login_with_password",profile);
 assert.deepEqual((await second(library)).value.data,data);
 assert.equal((await second(library,{revision:1,data:base})).status,200);
 assert.deepEqual((await call(library)).value.data,data);
 const other=await register();
 assert.equal((await other.call(library)).value.data,null);
});
test("reject malformed audio settings and oversized listening logs",async()=>{
 const {call}=await register();
 const sound={mode:"gapless",fade:1000,bands:[0,0,0]};
 for(const change of [{sound:{...sound,fade:3000}},{sound:{...sound,bands:[0,1]}},{sound:{...sound,bands:[0,7,1]}},{sound:{...sound,mode:"other"}},{plays:Array(201).fill({releaseId:"x",playedAt:new Date().toISOString()})},{plays:[{releaseId:"x",playedAt:"invalid"}]}]){
  assert.equal((await call(library,{revision:0,data:{...base,...change}})).status,400);
 }
 assert.equal((await call(library)).value.revision,0);
});

const prefs="account/notifications";
const openPair=async(name:string)=>Promise.all(["a","b"].map(s=>community(name+s,{messages:"everyone"})));
test("live change hints require the account and wake for direct messages and receipts",async()=>{
 const [a,b]=await openPair("livemusic");
 const mark=(await b.get("inbox")).cursor;
 const path="account/changes?after="+mark;
 assert.equal((await b.call(path,undefined,a.id)).status,403);
 const waiting=b.call(path,undefined,b.id);
 const sent=await a.post("message",{who:b.id,body:"Hi",nonce:randomUUID()});
 assert.equal((await waiting).value.changed,true);
 assert.equal((await b.get("settings")).messagesUnread,1);
 const cursor=(await a.get("inbox")).cursor;
 await b.post("read",{who:a.id,through:sent.id});
 assert.equal((await a.call("account/changes?after="+cursor,undefined,a.id)).value.changed,true);
 assert.equal((await a.get("chat","&who="+b.id)).rows[0].seen,true);
 assert.equal((await b.get("settings")).messagesUnread,0);
});
test("attachment retries are idempotent and the server validates every public recording",async()=>{
 const [a,b]=await openPair("trackcard");
 const m={who:b.id,nonce:randomUUID(),body:"I love this",attachment:{type:"song",id:"violet-skies"}};
 const first=await a.post("message",m);
 assert.equal((await a.post("message",m)).id,first.id);
 await a.post("message",{...m,attachment:{type:"song",id:"blue-hour"}},409);
 await a.post("message",{...m,nonce:randomUUID(),attachment:{type:"song",id:"hidden"}},422);
 const playlist={type:"playlist",name:"Sunrise",tracks:["blue-hour","violet-skies"]};
 await a.post("message",{...m,nonce:randomUUID(),attachment:playlist});
 await a.post("message",{...m,nonce:randomUUID(),attachment:{...playlist,tracks:["blue-hour","blue-hour"]}},400);
 await a.post("message",{...m,nonce:randomUUID(),attachment:{...playlist,tracks:["unknown"]}},422);
 const history=(await b.get("chat","&who="+a.id)).rows;
 assert.deepEqual(history.map((m:any)=>m.attachment),[playlist,m.attachment]);
 assert.equal((await b.get("notifications")).rows[0].media,"playlist");
 await b.post("block",{who:a.id});await a.post("message",m,404);
});
test("party invitations require the current host and intended recipient, and expire on closure",async()=>{
 const [a,b]=await openPair("invitecard"),c=await community("uninvited",{messages:"everyone"});
 const roomPath="account/rooms";
 const {room}=(await a.call(roomPath,{action:"create",track:"blue-hour"})).value;
 const message={who:b.id,nonce:randomUUID(),body:"Join us",attachment:{type:"party",id:room.id}};
 await c.post("message",message,409);
 const sent=await a.post("message",message);
 const redeem={action:"redeem",message:sent.id};
 assert.equal((await c.call(roomPath,redeem)).status,404);
 const joined=await b.call(roomPath,redeem);
 assert.equal(joined.value.room.id,room.id);assert.equal(joined.value.room.code,null);
 await b.call(roomPath,{action:"leave",room:room.id});
 await a.call(roomPath,{action:"end",room:room.id,revision:room.revision});
 assert.equal((await b.call(roomPath,redeem)).status,404);
});
test("per-category preferences silence notifications without dropping messages and dismiss is per recipient",async()=>{
 const [a,b]=await openPair("silence");
 const toggle={action:"toggle",category:"messages",enabled:false};
 assert.deepEqual((await b.call(prefs,toggle)).value.muted,["messages"]);
 assert.equal((await b.call(prefs,{...toggle,category:"other"})).status,400);
 const send=()=>a.post("message",{who:b.id,body:"Hello",nonce:randomUUID()});
 await send();assert.equal((await b.get("inbox")).unread,0);
 assert.equal((await b.get("inbox")).messagesUnread,1);
 await b.call(prefs,{...toggle,enabled:true});await send();await send();
 const id=(await b.get("notifications")).rows[0].id;
 await a.post("dismiss",{id});assert.equal((await b.get("notifications")).unread,2);
 await b.post("dismiss",{id});assert.equal((await b.get("notifications")).unread,1);
 await b.call(prefs,{action:"master",enabled:false});await send();
 assert.equal((await b.get("notifications")).unread,1);
});
test("push outbox respects device consent, receipts, logout and generic payloads",async()=>{
 const {drain,payload}=await import("../helpers/push");
 const [a,b]=await openPair("pushsample");
 const token=randomBytes(32).toString("hex");
 const register={action:"register",token};
 assert.equal((await b.call(prefs,{...register,token:"123"})).status,400);
 const reg=(await b.call(prefs,register)).value;
 assert.equal(reg.registered,true);assert.equal(reg.token,undefined);
 const send=()=>a.post("message",{who:b.id,body:"private body",nonce:randomUUID()});
 await send();const delivered:string[]=[];
 const check=()=>drain(async t=>{delivered.push(t);return "sent"});
 await check();await check();assert.deepEqual(delivered,[token]);
 assert.ok(!payload.includes("private body")&&!payload.includes(a.settings.name));
 const {id}=await send();await b.post("read",{who:a.id,through:id});await check();
 await send();await b.call(prefs,{action:"disable"});await check();
 await b.call(prefs,register);await send();await b.call("auth/logout",{});await check();
 assert.deepEqual(delivered,[token]);
});
test("push retries transient errors and retires invalid registrations",async()=>{
 const {drain}=await import("../helpers/push");
 const {sql}=await import("kysely");
 const [a,b]=await openPair("retryalert");
 const token=randomBytes(32).toString("hex");
 await b.call(prefs,{action:"register",token});
 await a.post("message",{who:b.id,body:"Hello",nonce:randomUUID()});
 let tries=0;
 await drain(async()=>{tries++;return "retry"});
 await drain(async()=>{tries++;return "retry"});
 assert.equal(tries,1);
 await sql`UPDATE sidewave_push_outbox SET due_at=now()`.execute(db);
 await drain(async()=>{tries++;return "expired"});
 assert.equal(tries,2);assert.equal((await b.call(prefs,{action:"get"})).value.registered,false);
});

test("muted party alerts, ordinary alerts and message badges remain independent",async()=>{
 const [a,b]=await openPair("partyalerts");
 await b.call(prefs,{action:"toggle",category:"parties",enabled:false});
 const {room}=(await a.call("account/rooms",{action:"create",track:"blue-hour"})).value;
 const send=()=>a.post("message",{who:b.id,body:"Listen",nonce:randomUUID(),attachment:{type:"party",id:room.id}});
 const invite=await send();
 await a.post("message",{who:b.id,body:"Hello",nonce:randomUUID()});
 await a.post("follow",{who:b.id});
 const alerts=await b.get("notifications");
 assert.equal(alerts.unread,2);assert.equal(alerts.messagesUnread,2);assert.equal(alerts.otherUnread,1);
 await b.post("block",{who:a.id});
 assert.equal((await b.call("account/rooms",{action:"redeem",message:invite.id})).status,404);
 assert.equal((await b.get("settings")).messagesUnread,0);
});
test("a stale host cannot issue or redeem a chat invitation",async()=>{
 const {sql}=await import("kysely");
 const [a,b]=await openPair("staleparty");
 const {room}=(await a.call("account/rooms",{action:"create",track:"blue-hour"})).value;
 const message={who:b.id,body:"Join",nonce:randomUUID(),attachment:{type:"party",id:room.id}};
 const sent=await a.post("message",message);
 await sql`UPDATE sidewave_participants SET seen=now()-interval '20 seconds' WHERE listener=${a.id}`.execute(db);
 assert.equal((await a.get("chat","&who="+b.id)).hostRoom,undefined);
 await a.post("message",{...message,nonce:randomUUID()},409);
 assert.equal((await b.call("account/rooms",{action:"redeem",message:sent.id})).status,404);
});

const tuning={history:false,balance:"fresh",feedback:{"violet-skies":"more","blue-hour":"less"},
 weekly:{week:"2026-01-05",ids:["violet-skies","night-service","glass-hours"]}};
test("discovery feedback and weekly order sync only to the current listener and survive older saves",async()=>{
 const {call,profile}=await register(), second=listener(), other=await register();
 const write=(revision:number,data:object)=>call(library,{revision,data:{...base,...data}});
 assert.equal((await write(0,{discovery:tuning})).status,200);
 assert.equal((await write(1,{saved:[]})).status,200);
 assert.equal((await second("auth/login_with_password",profile)).status,200);
 assert.deepEqual((await second(library)).value.data.discovery,tuning);
 assert.equal((await other.call(library)).value.data,null);
 assert.equal((await write(1,{discovery:{...tuning,weekly:null}})).status,409);
 assert.equal((await write(2,{discovery:{...tuning,weekly:null,feedback:{}}})).status,200);
 assert.deepEqual((await second(library)).value.data.discovery,{...tuning,weekly:null,feedback:{}});
});
test("invalid taste data and non-Monday weekly snapshots cannot change the library revision",async()=>{
 const {call}=await register();
 for(const extra of [
  {balance:"magic"},{history:0},{userId:22},{feedback:{"blue-hour":"save"}},{feedback:{"!":"more"}},
  {feedback:Object.fromEntries(Array.from({length:101},(_,i)=>["id-"+i,"more"]))},
  ...[{week:"2026-01-06"},{week:"2026-02-31"},{ids:[]},{ids:["a","a"]},{ids:["a","b","c","d","e","f"]},{title:"extra"}]
    .map(fields=>({weekly:{...tuning.weekly,...fields}}))
 ]) assert.equal((await call(library,{revision:0,data:{...base,discovery:{...tuning,...extra}}})).status,400);
 assert.deepEqual((await call(library)).value,{revision:0,data:null});
});
test("a discovery station stores a resumable queue alongside weekly picks",async()=>{
 const {call}=await register();
 const data={...base,discovery:tuning,queueOrder:tuning.weekly.ids,queueSettings:{source:"mix:radio-1082",title:"Nova Lane Radio",repeat:"off"},
 playback:{releaseId:"night-service",positionMs:2040}};
 assert.equal((await call(library,{revision:0,data})).status,200);
 assert.deepEqual((await call(library)).value.data,data);
});

const spokenSample={speed:1.25,progress:[{id:"the-sound-of-an-empty-room",ms:3220,done:false},
  {id:"last-ferry-1",ms:17600,done:true}],marks:[{id:"last-ferry-1",ms:5000}],books:["last-ferry"]};
test("spoken progress, book saves and bookmarks survive a second login and legacy updates",async()=>{
 const {call,profile}=await register(), second=listener(), other=await register();
 const write=(revision:number,data:object)=>call(library,{revision,data:{...base,...data}});
 assert.equal((await write(0,{spoken:spokenSample})).status,200);
 assert.equal((await write(1,{saved:["blue-hour"]})).status,200);
 assert.equal((await second("auth/login_with_password",profile)).status,200);
 assert.deepEqual((await second(library)).value.data.spoken,spokenSample);
 assert.equal((await other.call(library)).value.data,null);
 assert.equal((await write(1,{spoken:{...spokenSample,marks:[]}})).status,409);
 assert.equal((await write(2,{spoken:{...spokenSample,marks:[]}})).status,200);
 assert.deepEqual((await second(library)).value.data.spoken.marks,[]);
});
test("invalid spoken progress, duplicate bookmarks and device paths are rejected",async()=>{
 const {call}=await register();
 const p=spokenSample.progress[0], m=spokenSample.marks[0];
 for(const bad of [{speed:0},{speed:1.01},{progress:[p,p]},{progress:[{...p,done:1}]},
  {marks:[m,m]},{marks:[{id:"../file",ms:0}]},{marks:[{...m,ms:-1}]},{marks:[{...m,ms:2.1}]},
  {progress:[{...p,ms:86400001}]},{files:["file://private"]},{books:["book","book"]},
  {marks:Array.from({length:101},(_,ms)=>({...m,ms}))}]){
   assert.equal((await call(library,{revision:0,data:{...base,spoken:{...spokenSample,...bad}}})).status,400);
 }
 assert.deepEqual((await call(library)).value,{revision:0,data:null});
});


const artistPrefs={alerts:["nova-lane"],read:["violet-skies"],wishlist:{"nova-lane-tee":"M"},contribute:false};
test("artist collections carry editorial verification, date and playable album order",async()=>{
 const call=listener();
 const tracks=(await call("catalog?artist=nova-lane")).value.items;
 assert.deepEqual(tracks.map((r:any)=>r.id),["violet-skies","neon-rain","slow-motion"]);
 assert.ok(tracks.every((r:any)=>r.verified));
 const album=(await call("catalog?album=past-midnight")).value.items;
 assert.deepEqual(album.map((r:any)=>r.trackNumber),[1,2]);
 assert.ok(album.every((r:any)=>r.kind==="Album"&&r.releasedOn==="2026-12-15"));
 assert.equal((await call("catalog?artist=saint-static")).value.items[0].verified,false);
});
test("artist alert subscriptions, read receipts and sizes are private, guarded and backwards compatible",async()=>{
 const {call,profile}=await register(), other=await register(), second=listener();
 const save=(revision:number,p:object)=>call(library,{revision,data:{...base,artistPrefs:p}});
 for(const change of [{alerts:["x","x"]},{read:["bad id"]},{wishlist:{a:"BAD"}},{contribute:1},{verified:true}]){
  assert.equal((await save(0,{...artistPrefs,...change})).status,400);
 }
 assert.equal((await save(0,artistPrefs)).status,200);
 assert.equal((await call(library,{revision:1,data:base})).status,200);
 assert.equal((await save(1,{...artistPrefs,alerts:[]})).status,409);
 await second("auth/login_with_password",profile);
 assert.deepEqual((await second(library)).value.data.artistPrefs,artistPrefs);
 assert.equal((await other.call(library)).value.data,null);
});
test("28-day audience suppresses small groups and ignores private, old, duplicate and withdrawn plays",async()=>{
 const fans=[await register(),await register(),await register(),await register()];
 const url="catalog/audience?artist=nova-lane", get=async()=> (await listener()(url)).value.summary;
 for(const query of ["","?artist=bad%20id","?artist=nova-lane&day=1","?artist=x&artist=y"])
   assert.equal((await listener()("catalog/audience"+query)).status,400);
 const play=(releaseId:string,daysAgo=0)=>({releaseId,playedAt:new Date(Date.now()-daysAgo*86400000).toISOString()});
 async function send(i:number,contribute:boolean,revision:number){
   const p=play("neon-rain");
   const plays=[p,p,play("slow-motion",30),play("blue-hour"),...(i===0?[play("slow-motion")]:[])];
   assert.equal((await fans[i].call(library,{revision,data:{...base,plays,artistPrefs:{...artistPrefs,contribute}}})).status,200);
 }
 await send(0,true,0);await send(1,true,0);await send(2,false,0);await send(3,false,0);
 assert.equal(await get(),null);
 await send(2,true,1);
 assert.deepEqual(await get(),{listeners:3,plays:4,tracks:[{id:"neon-rain",plays:3}]});
 await db.updateTable("sidewaveTracks").set({published:false}).where("id","=","neon-rain").execute();
 try{assert.equal(await get(),null);}finally{
  await db.updateTable("sidewaveTracks").set({published:true}).where("id","=","neon-rain").execute();
 }
 await send(2,false,2);assert.equal(await get(),null);
});

const mixes="account/mixes";
const publish={action:"publish",profileRevision:1,title:"Night drive",tracks:["neon-rain","violet-skies","glass-hours"],revision:0};
const listed={private:false,listed:true};
test("the mix directory honors listing, consent, blocks and removal",async()=>{
 const a=await community("mixhidden"),b=await community("mixreader",listed);
 const detail={action:"detail",who:a.id};
 assert.equal((await listener()(mixes,detail)).status,401);
 assert.equal((await a.call(mixes,publish,b.id)).status,403);
 assert.equal((await a.call(mixes,{...publish,profileRevision:10})).status,409);
 const result=await a.call(mixes,publish);
 assert.equal(result.status,200);
 assert.equal((await b.call(mixes,detail)).status,404);
 await b.post("follow",{who:a.id});
 assert.equal((await b.call(mixes,detail)).status,404);
 await a.post("approve",{who:b.id});
 assert.equal((await b.get("person","&who="+a.id)).person.hasMix,true);
 const page=await b.call(mixes,{action:"browse",mode:"following"});
 assert.equal(page.status,200);
 assert.equal(page.value.mixes[0].id,a.id);
 assert.deepEqual(page.value.mixes[0].tracks,publish.tracks);
 assert.equal((await b.call(mixes,{action:"browse",query:"mixhidden"})).value.mixes.length,0);
 const like={action:"heart",who:a.id,revision:result.value.revision,liked:true};
 assert.equal((await b.call(mixes,like)).status,200);
 assert.equal((await b.call(mixes,like)).status,200);
 assert.equal((await b.call(mixes,{action:"browse",mode:"liked"})).value.mixes[0].hearts,1);
 await a.post("block",{who:b.id});
 assert.equal((await b.call(mixes,detail)).status,404);
 assert.equal((await b.call(mixes,like)).status,404);
 assert.equal((await b.call(mixes,{action:"browse",mode:"liked"})).value.mixes.length,0);
 assert.equal((await a.call(mixes,{action:"detail",who:a.id})).value.mix.hearts,0);
});
test("published snapshots are versioned independently of the library, overlap ranks available music",async()=>{
 const a=await community("tunesalpha",listed),b=await community("tunesbeta",listed),c=await community("tunesgamma",listed);
 await b.call(library,{data:base,revision:0});
 const version=(await a.call(mixes,publish)).value.revision;
 assert.equal((await a.call(mixes,publish)).status,409);
 await b.call(mixes,{...publish,tracks:["glass-hours"]});
 await c.call(mixes,{...publish,tracks:["slow-motion"]});
 const browse=(await b.call(mixes,{action:"browse",query:"tunes"})).value;
 assert.deepEqual(browse.mixes.map((p:any)=>p.id),[a.id,c.id]);
 assert.deepEqual(browse.mixes[0].common,["glass-hours"]);
 assert.equal(JSON.stringify(browse).includes("Travel"),false);
 assert.equal((await b.call(mixes,{...publish,tracks:["neon-rain","neon-rain"]})).status,400);
 assert.equal((await a.call(mixes,{...publish,tracks:["unavailable"]})).status,422);
 const updated=await a.call(mixes,{...publish,title:"Spring",revision:version});
 assert.equal(updated.status,200);
 assert.equal((await a.call(mixes,{action:"unpublish",revision:version})).status,409);
 assert.equal((await a.call(mixes,{action:"unpublish",revision:updated.value.revision})).status,200);
 assert.equal((await b.call(mixes,{action:"detail",who:a.id})).status,404);
 const again=await a.call(mixes,publish);
 assert.notEqual(again.value.revision,version);
 await db.updateTable("sidewaveTracks").set({published:false}).where("id","=","neon-rain").execute();
 try{
  const res=await b.call(mixes,{action:"detail",who:a.id});
  assert.deepEqual(res.value.mix.tracks,["violet-skies","glass-hours"]);
 } finally { await db.updateTable("sidewaveTracks").set({published:true}).where("id","=","neon-rain").execute(); }
});
test("only the recipient can accept an addressed invitation once and only the owner can send",async()=>{
 const a=await community("turntable",listed),b=await community("walkman",listed),c=await community("quicktune",listed);
 const sharedMix=await newMix(a.call);
 const offer={action:"invite",playlist:sharedMix.id,who:b.id,role:"editor"};
 assert.equal((await a.call(mixes,offer)).status,403);
 await a.post("follow",{who:b.id});await b.post("follow",{who:a.id});
 assert.equal((await b.call(mixes,{...offer,who:a.id})).status,404);
 const people=await a.call(mixes,{action:"friends",playlist:sharedMix.id});
 assert.equal(people.value.friends[0].id,b.id);
 const invite=await a.call(mixes,offer);
 assert.equal(invite.status,200);
 assert.equal((await a.call(mixes,offer)).status,409);
 const inbox=(await b.call(mixes,{action:"inbox"})).value;
 assert.equal(inbox.invites[0].id,invite.value.id);
 assert.equal(inbox.invites[0].sent,false);
 assert.equal((await b.call(shared+"?id="+sharedMix.id)).status,404);
 const accept={action:"respond",id:invite.value.id,decision:"accept"};
 assert.equal((await c.call(mixes,accept)).status,410);
 assert.equal((await a.call(mixes,accept)).status,410);
 const replies=await Promise.all([b.call(mixes,accept),b.call(mixes,accept)]);
 assert.deepEqual(replies.map(r=>r.status).sort(),[200,410]);
 const joined=await view(b.call,sharedMix.id);
 assert.equal(joined.role,"editor");
 assert.equal(joined.revision,2);
 assert.equal((await b.call(shared,{action:"edit",id:joined.id,revision:2,name:"Amended",releaseIds:["neon-rain"]})).status,200);
 assert.equal((await view(a.call,joined.id)).name,"Amended");
 assert.equal((await a.call(mixes,offer)).status,409);
});
test("decline, cancel, expiry and breaking a mutual follow invalidate listener invites",async()=>{
 const a=await community("tigerroom",listed),b=await community("twinpond",listed);
 await a.post("follow",{who:b.id});await b.post("follow",{who:a.id});
 const playlist=(await newMix(a.call)).id;
 for(const op of ["decline","cancel","expire","unfollow","block"]){
  const {value}=await a.call(mixes,{action:"invite",playlist,who:b.id,role:"viewer"});
  assert.ok(value.id);
  const req={action:"respond",id:value.id};
  if(op==="unfollow"||op==="block")await a.post(op,{who:b.id});
  else if(op==="expire"){
   const {sql}=await import("kysely");
   await sql`UPDATE sidewave_friend_invites SET expires=now()-interval '1 minute' WHERE id=${value.id}`.execute(db);
  }else assert.equal((await (op==="decline"?b:a).call(mixes,{...req,decision:op})).status,200);
  assert.equal((await b.call(mixes,{...req,decision:"accept"})).status,410);
  assert.equal((await b.call(mixes,{action:"inbox"})).value.invites.length,0);
  if(op==="unfollow")await a.post("follow",{who:b.id});
 }
});


test("player preferences survive a second login and older clients without leaking to another listener", async () => {
  const { call, profile, id } = await register();
  const other = await register();
  const playerPrefs = { speed: 1.25, haptics: false, expandedQueue: true };
  const data = { ...base, playerPrefs, queueOrder: ["glass-hours", "blue-hour"] };
  assert.equal((await call(library, { revision: 0, data }, other.id)).status, 403);
  assert.equal((await call(library, { revision: 0, data }, id)).status, 200);
  assert.equal((await other.call(library)).value.data, null);
  const second = listener();
  await second("auth/login_with_password", profile);
  assert.deepEqual((await second(library)).value.data, data);
  assert.equal((await second(library, { revision: 1, data: base })).status, 200);
  assert.equal((await call(library, { revision: 1, data: {
    ...data, playerPrefs: { ...playerPrefs, speed: 2 },
  }})).status, 409);
  assert.deepEqual((await call(library)).value.data.playerPrefs, playerPrefs);
});

test("only supported music speeds and boolean player switches reach the library", async () => {
  const { call } = await register();
  const save = (revision: number, overrides: object) =>
    call(library, { revision, data: { ...base,
      playerPrefs: { speed: 1, haptics: true, expandedQueue: false, ...overrides },
    }});
  for (const invalid of [{ speed: 0 }, { speed: 1.2 }, { speed: "1" }, { speed: 3 },
    { haptics: null }, { expandedQueue: 1 }, { outputName: "private" }]) {
    assert.equal((await save(0, invalid)).status, 400);
  }
  assert.deepEqual((await call(library)).value, { revision: 0, data: null });
  for (const [revision, speed] of [0.75, 1, 1.25, 1.5, 1.75, 2].entries()) {
    assert.equal((await save(revision, { speed })).status, 200);
    assert.equal((await call(library)).value.data.playerPrefs.speed, speed);
  }
});
