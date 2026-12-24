"use strict";
const http=require("node:http"),crypto=require("node:crypto");
const PORT=Number(process.env.PORT||8787),BASE=(process.env.MODEL_BASE_URL||"").replace(/\/$/,"");
const KEY=process.env.MODEL_API_KEY||"",TOKEN=process.env.API_TOKEN||"",MODEL=process.env.MODEL_NAME||"roblox-english";
const sessions=new Map(),MAX=128*1024;
const SYSTEM="You are LuqBr Roblox AI, an English-only Roblox Studio and Luau development specialist. Produce valid Luau, secure server-authoritative gameplay, validate RemoteEvents, explain Studio setup, and never claim code was run or a game published.";
function send(res,status,obj){res.writeHead(status,{"content-type":"application/json","cache-control":"no-store","access-control-allow-origin":"*"});res.end(JSON.stringify(obj));}
function body(req){return new Promise((ok,no)=>{let s="";req.on("data",c=>{s+=c;if(s.length>MAX){no(Error("Body too large"));req.destroy();}});req.on("end",()=>{try{ok(JSON.parse(s||"{}"));}catch{no(Error("Invalid JSON"));}});req.on("error",no);});}
function text(v,n){return typeof v==="string"?v.trim().slice(0,n):"";}
function auth(req){return !TOKEN||req.headers.authorization==="Bearer "+TOKEN;}
async function completion(messages,stream,onDelta){
 if(!BASE)throw Error("No model configured. Set MODEL_BASE_URL to an OpenAI-compatible inference endpoint.");
 const r=await fetch(BASE+"/chat/completions",{method:"POST",headers:{"content-type":"application/json",...(KEY?{authorization:"Bearer "+KEY}:{})},body:JSON.stringify({model:MODEL,messages,temperature:.35,stream})});
 if(!r.ok)throw Error("Model endpoint HTTP "+r.status);
 if(!stream){const j=await r.json();return j.choices?.[0]?.message?.content||"";}
 const reader=r.body.getReader(),decoder=new TextDecoder();let buf="";
 while(true){const x=await reader.read();if(x.done)break;buf+=decoder.decode(x.value,{stream:true});const lines=buf.split("\n");buf=lines.pop()||"";for(const line of lines){if(!line.startsWith("data:"))continue;const d=line.slice(5).trim();if(d==="[DONE]")return;try{const j=JSON.parse(d),v=j.choices?.[0]?.delta?.content;if(typeof v==="string")onDelta(v);}catch{}}}
}
function fallback(prompt){
 const p=[],add=(name,shape,size,position,color,material)=>p.push({name,shape,size,position,color,material});
 const s=prompt.toLowerCase();
 if(s.includes("tree")){add("Trunk","Cylinder",[2,9,2],[0,4.5,0],"Reddish brown","Wood");add("Canopy","Ball",[10,10,10],[0,11,0],"Earth green","Grass");}
 else if(s.includes("house")){add("HouseBase","Block",[14,9,12],[0,4.5,0],"Bright orange","WoodPlanks");add("Roof","Wedge",[16,5,14],[0,11,0],"Really red","Slate");}
 else if(s.includes("tower")){add("Tower","Block",[8,24,8],[0,12,0],"Dark stone grey","Slate");}
 else{add("Foundation","Block",[12,1,12],[0,0,0],"Dark stone grey","Concrete");add("Body","Block",[8,8,8],[0,4.5,0],"Bright blue","SmoothPlastic");add("Top","Wedge",[10,3,10],[0,10,0],"Bright yellow","SmoothPlastic");}
 return {name:"Generated Model",description:"Starter procedural blueprint for "+prompt.slice(0,120),parts:p};
}
function validate(b){
 const allowed=new Set(["Block","Ball","Cylinder","Wedge","CornerWedge"]);
 if(!b||!Array.isArray(b.parts)||!b.parts.length)throw Error("Blueprint has no parts");
 return {name:text(b.name,60)||"Generated Model",description:text(b.description,240),parts:b.parts.slice(0,80).map((p,i)=>{
 const vec=(v,d)=>Array.isArray(v)&&v.length===3?v.map(n=>Math.max(-500,Math.min(500,Number(n)||0))):d;
 return {name:text(p.name,50)||"Part"+(i+1),shape:allowed.has(p.shape)?p.shape:"Block",size:vec(p.size,[2,2,2]).map(n=>Math.max(.2,Math.min(100,Math.abs(n)))),position:vec(p.position,[0,i*2,0]),color:text(p.color,40)||"Medium stone grey",material:text(p.material,30)||"SmoothPlastic"};
 })};
}
async function makeModel(prompt){
 if(!BASE)return fallback(prompt);
 const raw=await completion([{role:"system",content:"Return only JSON: name, description, parts. Each part has name, shape (Block/Ball/Cylinder/Wedge/CornerWedge), size [x,y,z], position [x,y,z], color (Roblox BrickColor name), material (Roblox Material name). Max 80 parts. No code."},{role:"user",content:prompt}],false);
 const a=raw.indexOf("{"),z=raw.lastIndexOf("}");if(a<0||z<=a)throw Error("Model returned invalid JSON");
 return validate(JSON.parse(raw.slice(a,z+1)));
}
const server=http.createServer(async(req,res)=>{
 const u=new URL(req.url,"http://localhost");
 if(req.method==="OPTIONS"){res.writeHead(204,{"access-control-allow-origin":"*","access-control-allow-methods":"GET,POST,OPTIONS","access-control-allow-headers":"content-type,authorization"});return res.end();}
 if(u.pathname==="/health"&&req.method==="GET")return send(res,200,{ok:true,service:"luqbr-roblox-ai",modelConfigured:!!BASE});
 if(!auth(req))return send(res,401,{error:"Unauthorized"});
 if(u.pathname==="/v1/models"&&req.method==="GET")return send(res,200,{data:[{id:MODEL,configured:!!BASE}]});
 if(u.pathname==="/v1/chat"&&req.method==="POST"){
  try{const b=await body(req),prompt=text(b.prompt,12000);if(!prompt)return send(res,400,{error:"prompt required"});
   const id=crypto.randomUUID(),s={chunks:[],done:false,error:null,updated:Date.now()};sessions.set(id,s);send(res,202,{sessionId:id});
   const hist=Array.isArray(b.history)?b.history.slice(-12).map(m=>({role:m.role==="assistant"?"assistant":"user",content:text(m.content,6000)})):[];
   completion([{role:"system",content:SYSTEM},...hist,{role:"user",content:prompt}],true,t=>{s.chunks.push(t);s.updated=Date.now();})
    .catch(e=>{s.error=e.message;s.chunks.push("\n[API] "+e.message);}).finally(()=>{s.done=true;s.updated=Date.now();});return;
  }catch(e){return send(res,400,{error:e.message});}
 }
 const m=u.pathname.match(/^\/v1\/chat\/([a-f0-9-]+)\/stream$/i);
 if(m&&req.method==="GET"){const s=sessions.get(m[1]);if(!s)return send(res,404,{error:"Session expired"});const n=Math.max(0,Number(u.searchParams.get("after")||0));return send(res,200,{chunks:s.chunks.slice(n),next:s.chunks.length,done:s.done,error:s.error});}
 if(u.pathname==="/v1/model"&&req.method==="POST"){try{const b=await body(req),p=text(b.prompt,2000);if(!p)return send(res,400,{error:"prompt required"});return send(res,200,{blueprint:await makeModel(p)});}catch(e){return send(res,502,{error:e.message});}}
 if(u.pathname==="/v1/plan"&&req.method==="POST"){try{const b=await body(req),p=text(b.prompt,6000);return send(res,200,{plan:{title:text(b.title,80)||"New Roblox Game",prompt:p,systems:["Core gameplay loop","Round/progression system","Server-authoritative rewards","UI and onboarding","Testing checklist"],status:"planning"}});}catch(e){return send(res,400,{error:e.message});}}

 if(u.pathname==="/v1/game"&&req.method==="POST"){
  try{
   const b=await body(req),prompt=text(b.prompt,6000);
   if(!prompt)return send(res,400,{error:"prompt required"});
   const raw=await completion([
    {role:"system",content:"Create a small but playable Roblox Studio game project. Return only JSON with title, summary, files. files is an array of 2 to 8 objects: name, container (ServerScriptService, StarterPlayerScripts, or ReplicatedStorage), kind (script, local, module), source (valid Luau). Include a server-authoritative gameplay loop and a client UI/controller where useful. Use only Roblox APIs, no external URLs, no require asset ids, no hidden admin backdoors, no obfuscation, no data exfiltration. Keep each source under 12000 characters."},
    {role:"user",content:prompt}
   ],false);
   const i=raw.indexOf("{"),j=raw.lastIndexOf("}");
   if(i<0||j<=i)throw Error("Model returned invalid project JSON");
   const project=JSON.parse(raw.slice(i,j+1));
   if(!Array.isArray(project.files))throw Error("Project has no files");
   const allowed=new Set(["ServerScriptService","StarterPlayerScripts","ReplicatedStorage"]);
   const files=project.files.slice(0,8).map((f,n)=>({
    name:text(f.name,60)||"Generated"+(n+1),
    container:allowed.has(f.container)?f.container:"ServerScriptService",
    kind:["script","local","module"].includes(f.kind)?f.kind:"script",
    source:text(f.source,12000)
   })).filter(f=>f.source.length>0);
   if(!files.length)throw Error("Project contained no usable scripts");
   return send(res,200,{title:text(project.title,80)||"Generated Roblox Game",summary:text(project.summary,300),files});
  }catch(e){return send(res,502,{error:e.message});}
 }
 return send(res,404,{error:"Not found"});
});
setInterval(()=>{const cutoff=Date.now()-600000;for(const [id,s] of sessions)if(s.done&&s.updated<cutoff)sessions.delete(id);},60000).unref();
server.listen(PORT,"0.0.0.0",()=>console.log("LuqBr Roblox AI API on "+PORT+"; model configured: "+!!BASE));