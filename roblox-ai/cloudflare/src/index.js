const DEFAULT_MODEL = "@cf/qwen/qwen2.5-coder-32b-instruct";
const MODELS = [
  { id: "@cf/qwen/qwen2.5-coder-32b-instruct", label: "Qwen 2.5 Coder 32B" },
  { id: "@cf/zai-org/glm-5.3", label: "GLM 5.3 Coding" },
  { id: "@cf/qwen/qwen3.8-27b", label: "Qwen 3.8 27B" },
  { id: "@cf/mistral/mistral-7b-instruct-v0.2-lora", label: "Mistral 7B LoRA base" }
];
const SYSTEM = "You are LuqBr Roblox AI. Work in English. You are an expert Roblox Studio game engineer and procedural polygon modeller. Write secure server-authoritative Luau, validate all client requests, and never claim code was run or a game published.";
const cors = { "access-control-allow-origin": "*", "access-control-allow-methods": "GET,POST,OPTIONS", "access-control-allow-headers": "content-type,authorization", "cache-control": "no-store" };
const json = (data, status=200) => new Response(JSON.stringify(data), {status,headers:{...cors,"content-type":"application/json"}});
const str = (v,n=6000) => typeof v === "string" ? v.trim().slice(0,n) : "";
async function readBody(req) { try { return await req.json(); } catch { throw new Error("Invalid JSON body"); } }
function modelId(value) { const found=MODELS.find(x=>x.id===value); return found ? found.id : DEFAULT_MODEL; }
function adapterId(value,model) { return model==="@cf/mistral/mistral-7b-instruct-v0.2-lora" ? str(value,120) : ""; }
function parseJson(text) {
  const start=text.indexOf("{"), end=text.lastIndexOf("}");
  if(start<0 || end<=start) throw new Error("Model did not return valid JSON");
  return JSON.parse(text.slice(start,end+1));
}
async function generate(env, model, messages, max_tokens=8000, lora="") {
  const result=await env.AI.run(model,{messages,max_tokens,temperature:0.25,...(lora?{lora}:{})});
  if(typeof result==="string") return result;
  return result.response || result.result?.response || result.choices?.[0]?.message?.content || JSON.stringify(result);
}
function validateMesh(data) {
  if(!data || !Array.isArray(data.vertices) || !Array.isArray(data.triangles)) throw new Error("Mesh JSON needs vertices and triangles");
  if(data.vertices.length<3 || data.vertices.length>12000 || data.triangles.length<1 || data.triangles.length>20000) throw new Error("Mesh exceeds geometry limits");
  const vertices=data.vertices.map((v)=>{
    if(!Array.isArray(v)||v.length!==3||!v.every(Number.isFinite)) throw new Error("Invalid vertex");
    return v.map(n=>Math.max(-100,Math.min(100,n)));
  });
  const triangles=data.triangles.map(t=>{
    if(!Array.isArray(t)||t.length!==3||!t.every(Number.isInteger)) throw new Error("Invalid triangle");
    const a=t.map(i=>i-1);
    if(a.some(i=>i<0||i>=vertices.length)||new Set(a).size!==3) throw new Error("Triangle index out of range");
    return a.map(i=>i+1);
  });
  return {name:str(data.name,60)||"LuqBr Polygon Mesh",description:str(data.description,300),color:str(data.color,40)||"Medium stone grey",vertices,triangles};
}
async function generateMesh(env, model, prompt, lora="") {
  const raw=await generate(env,model,[
    {role:"system",content:"Create an arbitrary polygonal 3D mesh for a Roblox EditableMesh. Return ONLY JSON: {name,description,color,vertices,triangles}. vertices: array of [x,y,z] local-space coordinates. triangles: array of 1-based [a,b,c] indices. Make a recognizable detailed low-poly object with a good silhouette, not a primitive. Use closed geometry where practical, consistent winding, no degenerate triangles. Max 12000 vertices and 20000 triangles. Coordinates -100..100. Use one mesh. No markdown."},
    {role:"user",content:prompt}
  ],12000,lora);
  return validateMesh(parseJson(raw));
}
async function generateGame(env,model,prompt,lora="") {
 const raw=await generate(env,model,[
  {role:"system",content:"Generate a playable Roblox Studio starter game. Return ONLY JSON {title,summary,files}. files array 2-12 objects {name,container,kind,source}. container is ServerScriptService, StarterPlayerScripts, ReplicatedStorage. kind is script, local, module. Include a working server-authoritative gameplay loop, client UI/controller, and shared module only if needed. Validate RemoteEvents server-side. No require(asset IDs), external URLs, backdoors, obfuscation, or data exfiltration. Luau only. Each source <=14000 chars."},
  {role:"user",content:prompt}
 ],12000,lora);
 const project=parseJson(raw),allowed=new Set(["ServerScriptService","StarterPlayerScripts","ReplicatedStorage"]);
 if(!Array.isArray(project.files)) throw new Error("Generated project has no files");
 const files=project.files.slice(0,12).map((f,i)=>({
  name:str(f.name,60)||"Generated"+(i+1),
  container:allowed.has(f.container)?f.container:"ServerScriptService",
  kind:["script","local","module"].includes(f.kind)?f.kind:"script",
  source:str(f.source,14000)
 })).filter(f=>f.source);
 if(!files.length) throw new Error("No usable Luau files were generated");
 return {title:str(project.title,80)||"LuqBr Generated Game",summary:str(project.summary,300),files};
}
export class ChatSession {
 constructor(ctx,env){this.ctx=ctx;this.env=env;this.state={chunks:[],done:false,error:null};}
 async fetch(request) {
  const url=new URL(request.url);
  if(request.method==="POST" && url.pathname==="/start"){
   const body=await readBody(request);
   if(this.state.started) return json({error:"Session already started"},409);
   this.state.started=true;
   await this.ctx.storage.put("chat",this.state);
   this.ctx.waitUntil(this.run(body));
   return json({ok:true});
  }
  if(request.method==="GET" && url.pathname==="/poll"){
   const after=Math.max(0,Number(url.searchParams.get("after")||0));
   const saved=await this.ctx.storage.get("chat") || this.state;
   return json({chunks:saved.chunks.slice(after),next:saved.chunks.length,done:saved.done,error:saved.error});
  }
  return json({error:"Not found"},404);
 }
 async run(body) {
  try {
   const model=modelId(body.model),lora=adapterId(body.lora,model),history=Array.isArray(body.history)?body.history.slice(-10).map(m=>({role:m.role==="assistant"?"assistant":"user",content:str(m.content,5000)})):[];
   const prompt=str(body.prompt,12000);
   const stream=await this.env.AI.run(model,{messages:[{role:"system",content:SYSTEM},...history,{role:"user",content:prompt}],stream:true,max_tokens:6000,...(lora?{lora}:{})});
   if(!stream || !stream.getReader) throw new Error("Model streaming is unavailable for this model");
   const reader=stream.getReader(),decoder=new TextDecoder();let pending="";
   while(true){
    const {value,done}=await reader.read();if(done)break;
    pending+=decoder.decode(value,{stream:true});
    const lines=pending.split("\n");pending=lines.pop()||"";
    for(const line of lines){
     const trimmed=line.trim();if(!trimmed||trimmed==="data: [DONE]")continue;
     const raw=trimmed.startsWith("data:")?trimmed.slice(5).trim():trimmed;
     try {const item=JSON.parse(raw);const piece=item.response||item.choices?.[0]?.delta?.content||item.text||"";if(piece){this.state.chunks.push(piece);await this.ctx.storage.put("chat",this.state);}}
     catch { if(!trimmed.startsWith("data:")) {this.state.chunks.push(trimmed);await this.ctx.storage.put("chat",this.state);} }
    }
   }
   if(pending.trim()){
    try{const item=JSON.parse(pending.replace(/^data:\s*/,""));const piece=item.response||item.choices?.[0]?.delta?.content||item.text||"";if(piece){this.state.chunks.push(piece);await this.ctx.storage.put("chat",this.state);}}catch{}
   }
  } catch(e) { this.state.error=e.message;this.state.chunks.push("\n[API error] "+e.message); }
  finally {this.state.done=true;await this.ctx.storage.put("chat",this.state);}
 }
}
export default {
 async fetch(request,env) {
  const url=new URL(request.url);
  if(request.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
  if(url.pathname==="/health")return json({ok:true,service:"LuqBr Roblox AI",provider:"Cloudflare Workers AI",models:MODELS.map(x=>x.id),defaultModel:DEFAULT_MODEL,authenticationRequired:false,publicApi:true});
  // Public endpoint: protect expensive inference routes with Cloudflare edge rate limiting.
  if(request.method==="POST" && ["/v1/chat","/v1/model","/v1/game"].includes(url.pathname)){
   const ip=request.headers.get("cf-connecting-ip")||"unknown";
   const {success}=await env.API_LIMITER.limit({key:ip});
   if(!success)return json({error:"Rate limit reached. Wait a minute and try again."},429);
  }
  if(url.pathname==="/v1/models")return json({data:MODELS.map(x=>({id:x.id,object:"model"})),default:DEFAULT_MODEL,weightsHostedBy:"Cloudflare Workers AI"});
  if(url.pathname==="/v1/chat" && request.method==="POST"){
   try{const b=await readBody(request);if(!str(b.prompt,12000))return json({error:"prompt required"},400);
    const id=crypto.randomUUID(),stub=env.CHATS.get(env.CHATS.idFromName(id));
    const started=await stub.fetch("https://session/start",{method:"POST",headers:{"content-type":"application/json"},body:JSON.stringify(b)});
    if(!started.ok)return json({error:"Could not start chat"},500);
    return json({sessionId:id},202);
   }catch(e){return json({error:e.message},400);}
  }
  const chat=url.pathname.match(/^\/v1\/chat\/([a-f0-9-]+)\/stream$/i);
  if(chat && request.method==="GET"){
   const stub=env.CHATS.get(env.CHATS.idFromName(chat[1]));
   return stub.fetch("https://session/poll?after="+encodeURIComponent(url.searchParams.get("after")||"0"));
  }
  if(url.pathname==="/v1/model" && request.method==="POST"){
   try{const b=await readBody(request),prompt=str(b.prompt,2000);if(!prompt)return json({error:"prompt required"},400);
    const selected=modelId(b.model),mesh=await generateMesh(env,selected,prompt,adapterId(b.lora,selected));return json({mesh});
   }catch(e){return json({error:e.message},502);}
  }
  if(url.pathname==="/v1/game" && request.method==="POST"){
   try{const b=await readBody(request),prompt=str(b.prompt,6000);if(!prompt)return json({error:"prompt required"},400);
    const selected=modelId(b.model);return json(await generateGame(env,selected,prompt,adapterId(b.lora,selected)));
   }catch(e){return json({error:e.message},502);}
  }
  return json({error:"Not found"},404);
 }
};