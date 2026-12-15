import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';
import { chromium } from 'playwright';
import { WebSocketServer, WebSocket } from 'ws';

const PORT = Number(process.env.PORT || 8090);
const TOKEN = process.env.LUQBR_ACCESS_PASSWORD || '';
const EXT_DIR = path.join(os.homedir(), 'luqbr-extensions');
const PROFILE = path.join(os.homedir(), 'luqbr-profile');
const MAX_UPLOAD = 250 * 1024 * 1024;
const MOBILE_HTML = fs.readFileSync(new URL('./mobile.html', import.meta.url), 'utf8');
fs.mkdirSync(EXT_DIR, {recursive:true}); fs.mkdirSync(PROFILE, {recursive:true});
if (TOKEN.length < 16) { console.error('LUQBR_ACCESS_PASSWORD must be at least 16 characters.'); process.exit(1); }
let context=null, browserPage=null, starting=null;
const clients=new Set();
function authorized(req,url){const h=req.headers.authorization||'';return (h.startsWith('Bearer ')?h.slice(7):'')===TOKEN||url.searchParams.get('token')===TOKEN;}
function json(res,code,data){res.writeHead(code,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','access-control-allow-origin':'*','access-control-allow-methods':'GET, POST, OPTIONS','access-control-allow-headers':'Authorization, Content-Type'});res.end(JSON.stringify(data));}
function safeName(s){return String(s||'').replace(/[^a-zA-Z0-9._-]/g,'_').slice(0,100)||'extension';}
function validManifest(dir){
 const file=path.join(dir,'manifest.json');if(!fs.existsSync(file)||!fs.statSync(file).isFile())return null;
 let m;try{m=JSON.parse(fs.readFileSync(file,'utf8'))}catch{return null}
 if(![2,3].includes(Number(m.manifest_version))||!m.name||!m.version)return null;
 const missing=[],check=p=>{if(typeof p==='string'&&!fs.existsSync(path.resolve(dir,p)))missing.push(p)};
 for(const cs of(m.content_scripts||[]))for(const p of[...(cs.js||[]),...(cs.css||[])])check(p);
 if(m.background?.service_worker)check(m.background.service_worker);
 for(const p of(m.background?.scripts||[]))check(p);
 for(const p of[m.action?.default_popup,m.browser_action?.default_popup,m.options_page,m.options_ui?.page])check(p);
 for(const icon of Object.values(m.icons||{}))check(icon);
 return{manifest:m,missing};
}
function extensions(){return fs.readdirSync(EXT_DIR,{withFileTypes:true}).filter(x=>x.isDirectory()).flatMap(ent=>{
 const dir=path.join(EXT_DIR,ent.name),p=validManifest(dir);if(!p)return[];const m=p.manifest;
 return[{id:ent.name,name:m.name,version:m.version,manifest_version:Number(m.manifest_version),description:m.description||'',permissions:m.permissions||[],host_permissions:m.host_permissions||[],content_script_matches:[...new Set((m.content_scripts||[]).flatMap(x=>x.matches||[]))],content_scripts:(m.content_scripts||[]).length,missing_files:p.missing,enabled:p.missing.length===0}];
});}
function findManifest(dir,depth=5){if(fs.existsSync(path.join(dir,'manifest.json')))return dir;if(!depth)return null;for(const e of fs.readdirSync(dir,{withFileTypes:true}))if(e.isDirectory()&&!e.isSymbolicLink()){const f=findManifest(path.join(dir,e.name),depth-1);if(f)return f;}return null;}
async function launchBrowser(){
 if(starting)return starting;
 starting=(async()=>{
  const prev=browserPage?.url();if(context){await context.close().catch(()=>{});context=null;browserPage=null;}
  const dirs=extensions().filter(x=>x.enabled).map(x=>path.join(EXT_DIR,x.id));
  const args=['--no-sandbox','--disable-dev-shm-usage','--no-first-run','--no-default-browser-check','--window-size=412,915'];
  if(dirs.length)args.push('--disable-extensions-except='+dirs.join(','),'--load-extension='+dirs.join(','));
  context=await chromium.launchPersistentContext(PROFILE,{headless:false,viewport:{width:412,height:915},deviceScaleFactor:1,isMobile:true,hasTouch:true,args,ignoreDefaultArgs:['--disable-extensions']});
  browserPage=context.pages()[0]||await context.newPage();
  if(prev&&/^https?:\/\//i.test(prev))await browserPage.goto(prev,{waitUntil:'domcontentloaded'}).catch(()=>{});
  else if(!browserPage.url()||browserPage.url()==='about:blank')await browserPage.goto('https://www.google.com',{waitUntil:'domcontentloaded'});
 })();
 try{await starting}finally{starting=null}
}
async function body(req,max=MAX_UPLOAD){const a=[];let n=0;for await(const c of req){n+=c.length;if(n>max)throw Error('Upload exceeds 250 MB limit');a.push(c)}return Buffer.concat(a);}
function installZip(data){
 const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'luqbr-zip-'));
 try{
  const zip=path.join(tmp,'extension.zip'),out=path.join(tmp,'out');fs.writeFileSync(zip,data);fs.mkdirSync(out);
  const entries=execFileSync('unzip',['-Z1',zip],{encoding:'utf8',maxBuffer:16*1024*1024}).split('\n').filter(Boolean);
  for(const entry of entries){const n=entry.replace(/\\/g,'/');if(n.startsWith('/')||/^[A-Za-z]:/.test(n)||n.split('/').some(x=>x==='..'))throw Error('Unsafe ZIP path rejected: '+entry);}
  execFileSync('unzip',['-q',zip,'-d',out]);
  const root=findManifest(out);if(!root)throw Error('ZIP does not contain a valid manifest.json');
  const parsed=validManifest(root);if(!parsed)throw Error('Invalid extension manifest');
  if(parsed.missing.length)throw Error('Extension is missing files: '+parsed.missing.join(', '));
  const dest=path.join(EXT_DIR,safeName(parsed.manifest.name));fs.rmSync(dest,{recursive:true,force:true});
  fs.cpSync(root,dest,{recursive:true,dereference:false,filter:src=>!fs.lstatSync(src).isSymbolicLink()});
  return parsed.manifest.name;
 }finally{fs.rmSync(tmp,{recursive:true,force:true});}
}
async function sendAction(msg){
 if(!msg||typeof msg!=='object')return;
 if(msg.type==='navigate'){if(!/^https?:\/\//i.test(String(msg.url||'')))throw Error('Only http and https URLs are supported');await browserPage.goto(msg.url,{waitUntil:'domcontentloaded'});return;}
 if(msg.type==='back'){await browserPage.goBack({waitUntil:'domcontentloaded'}).catch(()=>{});return;}
 if(msg.type==='forward'){await browserPage.goForward({waitUntil:'domcontentloaded'}).catch(()=>{});return;}
 if(msg.type==='reload'){await browserPage.reload({waitUntil:'domcontentloaded'}).catch(()=>{});return;}
 if(msg.type==='newtab'){browserPage=await context.newPage();await browserPage.goto('https://www.google.com');return;}
 const session=await context.newCDPSession(browserPage);
 try{
  const x=Math.max(0,Math.min(412,Number(msg.x)||0)),y=Math.max(0,Math.min(915,Number(msg.y)||0));
  if(msg.type==='touchstart')await session.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:1}]});
  else if(msg.type==='touchend')await session.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  else if(msg.type==='scroll')await session.send('Input.dispatchMouseEvent',{type:'mouseWheel',x,y,deltaX:Number(msg.deltaX)||0,deltaY:Number(msg.deltaY)||0});
  else if(msg.type==='text'&&typeof msg.text==='string')await session.send('Input.insertText',{text:msg.text.slice(0,4000)});
  else if(msg.type==='key'&&typeof msg.key==='string'){
   const map={Backspace:'Backspace',Enter:'Enter',Tab:'Tab',Escape:'Escape',ArrowUp:'ArrowUp',ArrowDown:'ArrowDown',ArrowLeft:'ArrowLeft',ArrowRight:'ArrowRight',Delete:'Delete'};
   const key=map[msg.key];if(key){await session.send('Input.dispatchKeyEvent',{type:'keyDown',key});await session.send('Input.dispatchKeyEvent',{type:'keyUp',key});}
  }
 }finally{await session.detach().catch(()=>{});}
}
const server=http.createServer(async(req,res)=>{
 const url=new URL(req.url,'http://localhost');
 try{
  if(req.method==='OPTIONS'){res.writeHead(204,{'access-control-allow-origin':'*','access-control-allow-methods':'GET, POST, OPTIONS','access-control-allow-headers':'Authorization, Content-Type'});return res.end();}
  if(url.pathname.startsWith('/api/')){
   if(!authorized(req,url))return json(res,401,{error:'Unauthorized'});
   if(req.method==='GET'&&url.pathname==='/api/state')return json(res,200,{running:!!context,browser:'Chromium mobile viewport',extensions:extensions(),maxSessionHours:6});
   if(req.method==='POST'&&url.pathname==='/api/extensions/zip'){const name=installZip(await body(req));return json(res,200,{ok:true,installed:name,extensions:extensions(),restartRequired:true});}
   if(req.method==='POST'&&url.pathname==='/api/extensions/remove'){const b=JSON.parse((await body(req,1024*1024)).toString()||'{}');fs.rmSync(path.join(EXT_DIR,safeName(b.id)),{recursive:true,force:true});return json(res,200,{ok:true,extensions:extensions()});}
   if(req.method==='POST'&&url.pathname==='/api/extensions/reload'){await launchBrowser();return json(res,200,{ok:true,extensions:extensions()});}
   if(req.method==='POST'&&url.pathname==='/api/navigate'){const b=JSON.parse((await body(req,1024*1024)).toString()||'{}');if(!/^https?:\/\//i.test(String(b.url||'')))return json(res,400,{error:'Use http:// or https://'});await browserPage.goto(b.url,{waitUntil:'domcontentloaded'});return json(res,200,{ok:true,url:browserPage.url()});}
   return json(res,404,{error:'Unknown API route'});
  }
  if(url.pathname==='/health')return json(res,200,{ok:true,service:'LuqBr mobile Chromium'});
  if(url.pathname==='/'||url.pathname==='/mobile') {res.writeHead(200,{'content-type':'text/html; charset=utf-8','cache-control':'no-store'});return res.end(MOBILE_HTML);}
  res.writeHead(404);res.end('Not found');
 }catch(e){console.error(e);json(res,400,{error:e.message||'Runtime error'});}
});
const wss=new WebSocketServer({noServer:true,maxPayload:1024*1024});
server.on('upgrade',(req,socket,head)=>{
 const u=new URL(req.url,'http://localhost');
 if(u.pathname!=='/stream'||u.searchParams.get('token')!==TOKEN){socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n');socket.destroy();return;}
 wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws,req));
});
wss.on('connection',async ws=>{
 clients.add(ws);let cdp=null,closed=false;
 const close=async()=>{if(closed)return;closed=true;clients.delete(ws);if(cdp){try{await cdp.send('Page.stopScreencast')}catch{}await cdp.detach().catch(()=>{});cdp=null;}};
 ws.on('close',close);ws.on('error',close);
 try{
  await launchBrowser();if(!browserPage||browserPage.isClosed())browserPage=context.pages()[0]||await context.newPage();
  cdp=await context.newCDPSession(browserPage);await cdp.send('Page.enable');
  cdp.on('Page.screencastFrame',async e=>{
   if(ws.readyState!==WebSocket.OPEN)return;
   try{ws.send(JSON.stringify({type:'frame',data:e.data,width:412,height:915,sessionId:e.sessionId}),err=>{if(!err)cdp?.send('Page.screencastFrameAck',{sessionId:e.sessionId}).catch(()=>{});});}
   catch{await cdp?.send('Page.screencastFrameAck',{sessionId:e.sessionId}).catch(()=>{});}
  });
  await cdp.send('Page.startScreencast',{format:'jpeg',quality:65,maxWidth:824,maxHeight:1830,everyNthFrame:1});
  ws.send(JSON.stringify({type:'state',message:'Connected to remote Chromium'}));
  ws.on('message',async raw=>{try{const m=JSON.parse(raw.toString());if(m.type==='ack')return;await sendAction(m);}catch(e){if(ws.readyState===WebSocket.OPEN)ws.send(JSON.stringify({type:'error',message:e.message}));}});
 }catch(e){console.error('Stream error',e);if(ws.readyState===WebSocket.OPEN)ws.send(JSON.stringify({type:'error',message:e.message}));await close();}
});
await launchBrowser();
server.listen(PORT,'0.0.0.0',()=>console.log('LuqBr mobile runtime listening on '+PORT));
process.on('SIGTERM',async()=>{for(const c of clients)c.close();if(context)await context.close().catch(()=>{});server.close(()=>process.exit(0));});
