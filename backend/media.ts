import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import type { IncomingMessage,ServerResponse } from "node:http";
import { db } from "./helpers/db";

export function parseRange(header:string,size:number){
  const match=/^bytes=(\d*)-(\d*)$/i.exec(header.trim());
  if(!match||(!match[1]&&!match[2]))return null;
  const from=match[1]?Number(match[1]):Math.max(0,size-Number(match[2]));
  const to=match[1]&&match[2]?Math.min(size-1,Number(match[2])):size-1;
  if(!Number.isSafeInteger(from)||!Number.isSafeInteger(to)||from>to||from>=size)return null;
  return {from,to};
}

// The local server mirrors the published public previews on Floot's CDN.
// File names come from the stored track ID, never from the requested path.
export async function media(path:string,req:IncomingMessage,res:ServerResponse){
  if(req.method!=="GET"&&req.method!=="HEAD"){res.writeHead(405,{Allow:"GET, HEAD"}).end();return;}
  const row=await db.selectFrom("sidewaveTracks").select("id").where("published","=",true)
    .where("previewPath","=",path).executeTakeFirst();
  if(!row||!/^[a-z0-9-]{1,120}$/.test(row.id)){res.writeHead(404).end();return;}
  const file=new URL("../assets/previews/"+row.id+".mp3",import.meta.url);
  const info=await stat(file).catch(()=>null);
  if(!info?.isFile()||!info.size){res.writeHead(404).end();return;}
  const size=info.size,range=req.method==="GET"?req.headers.range:undefined;
  const slice=range?parseRange(range,size):{from:0,to:size-1};
  res.setHeader("Accept-Ranges","bytes");
  if(!slice){res.writeHead(416,{"Content-Range":"bytes */"+size}).end();return;}
  const {from,to}=slice;
  if(range)res.setHeader("Content-Range","bytes "+from+"-"+to+"/"+size);
  res.writeHead(range?206:200,{"Content-Type":"audio/mpeg","Content-Length":to-from+1,"Cache-Control":"public, max-age=300"});
  if(req.method==="HEAD"){res.end();return;}
  const stream=createReadStream(file,{start:from,end:to});
  res.on("close",()=>stream.destroy());
  stream.on("error",()=>res.destroy());
  stream.pipe(res);
}
