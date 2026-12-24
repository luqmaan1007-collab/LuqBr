package main

import (
 "encoding/json"
 "fmt"
 "os"
 "path/filepath"
 "strconv"
 "strings"
)

type webAPICall struct { Method string `json:"method"`; URL string `json:"url"`; Body string `json:"body,omitempty"`; TokenEnv string `json:"tokenEnv,omitempty"` }
type webProject struct {
 APIs []webAPICall `json:"apis,omitempty"`
 Title string `json:"title"`
 Width int `json:"width"`
 Height int `json:"height"`
 Background string `json:"background"`
 Shapes []webShape `json:"shapes"`
 Keys []webKey `json:"keys"`
 React bool `json:"react"`
 Mode string `json:"mode"`
 Level string `json:"level"`
 Speed float64 `json:"speed"`
 Gravity float64 `json:"gravity"`
 Ground float64 `json:"ground"`
 Jump float64 `json:"jump"`
 Finish float64 `json:"finish"`
 Obstacles []gameObstacle `json:"obstacles"`
}
type gameObstacle struct { Kind string; X,Y,W,H float64 }
type webShape struct { Kind string; Name string; Color string; X,Y,W,H float64 }
type webKey struct { Key string; Action string; Target string; Amount float64 }

func buildWeb(source,out string) error {
 if sourceBytes, readErr := os.ReadFile(source); readErr != nil { return readErr } else if strings.Contains(string(sourceBytes), "game first person horror") { return buildHorrorWeb(source,out) }
 data,err:=os.ReadFile(source);if err!=nil{return err}
 p:=webProject{Title:"ENGCODE Web Game",Width:960,Height:540,Background:"#101820",Speed:360,Gravity:1900,Ground:440,Jump:680,Finish:2400}
 for n,line:=range strings.Split(string(data),"\n") {
  line=strings.TrimSpace(line);if line==""||strings.HasPrefix(line,"#"){continue}
  f:=strings.Fields(line)
  switch {
  case strings.HasPrefix(line,"api "):
   method, endpoint, body, tokenEnv, parseErr := parseAPIStatement(line)
   if parseErr != nil { return fmt.Errorf("line %d: %w",n+1,parseErr) }
   p.APIs=append(p.APIs,webAPICall{Method:method,URL:endpoint,Body:body,TokenEnv:tokenEnv})
  case strings.HasPrefix(line,"window "):
   v,e:=strconv.Unquote(strings.TrimSpace(strings.TrimPrefix(line,"window ")));if e!=nil{return fmt.Errorf("line %d: window title must be quoted",n+1)};p.Title=v
  case strings.HasPrefix(line,"canvas "):
   if len(f)!=3{return fmt.Errorf("line %d: canvas WIDTH HEIGHT",n+1)}
   p.Width,err=strconv.Atoi(f[1]);if err!=nil{return fmt.Errorf("line %d: invalid width",n+1)}
   p.Height,err=strconv.Atoi(f[2]);if err!=nil{return fmt.Errorf("line %d: invalid height",n+1)}
   if p.Width<160||p.Width>4096||p.Height<120||p.Height>4096{return fmt.Errorf("line %d: dimensions out of range",n+1)}
  case strings.HasPrefix(line,"background "): p.Background=strings.TrimSpace(strings.TrimPrefix(line,"background "))
  case strings.HasPrefix(line,"2d rectangle "):
   if len(f)!=8{return fmt.Errorf("line %d: 2d rectangle NAME X Y WIDTH HEIGHT COLOR",n+1)}
   s:=webShape{Kind:"rectangle",Name:f[2],Color:f[7]}
   vals:=[]*float64{&s.X,&s.Y,&s.W,&s.H};for i,v:=range f[3:7]{*vals[i],err=strconv.ParseFloat(v,64);if err!=nil{return fmt.Errorf("line %d: invalid rectangle number",n+1)}}
   p.Shapes=append(p.Shapes,s)
  case strings.HasPrefix(line,"3d cube "):
   if len(f)!=6{return fmt.Errorf("line %d: 3d cube NAME X Y COLOR",n+1)}
   s:=webShape{Kind:"cube",Name:f[2],Color:f[5]}
   s.X,err=strconv.ParseFloat(f[3],64);if err!=nil{return fmt.Errorf("line %d: invalid cube X",n+1)}
   s.Y,err=strconv.ParseFloat(f[4],64);if err!=nil{return fmt.Errorf("line %d: invalid cube Y",n+1)}
   p.Shapes=append(p.Shapes,s)
  case strings.HasPrefix(line,"on key "):
   if len(f)!=6||f[1]!="key"||f[3]!="move"{return fmt.Errorf("line %d: on key KEY move NAME AMOUNT",n+1)}
   k:=webKey{Key:strings.Trim(f[2],"\""),Action:f[3],Target:f[4]}
   k.Amount,err=strconv.ParseFloat(f[5],64);if err!=nil{return fmt.Errorf("line %d: invalid movement amount",n+1)}
   p.Keys=append(p.Keys,k)
  case line=="game rhythm runner": p.Mode="rhythm"
  case strings.HasPrefix(line,"level "):
   v,e:=strconv.Unquote(strings.TrimSpace(strings.TrimPrefix(line,"level ")));if e!=nil{return fmt.Errorf("line %d: level name must be quoted",n+1)};p.Level=v
  case strings.HasPrefix(line,"speed "):
   p.Speed,err=strconv.ParseFloat(strings.TrimSpace(strings.TrimPrefix(line,"speed ")),64);if err!=nil||p.Speed<100||p.Speed>1000{return fmt.Errorf("line %d: speed must be 100..1000",n+1)}
  case strings.HasPrefix(line,"gravity "):
   p.Gravity,err=strconv.ParseFloat(strings.TrimSpace(strings.TrimPrefix(line,"gravity ")),64);if err!=nil||p.Gravity<200||p.Gravity>5000{return fmt.Errorf("line %d: gravity must be 200..5000",n+1)}
  case strings.HasPrefix(line,"ground "):
   p.Ground,err=strconv.ParseFloat(strings.TrimSpace(strings.TrimPrefix(line,"ground ")),64);if err!=nil||p.Ground<100||p.Ground>4096{return fmt.Errorf("line %d: invalid ground height",n+1)}
  case strings.HasPrefix(line,"jump "):
   p.Jump,err=strconv.ParseFloat(strings.TrimSpace(strings.TrimPrefix(line,"jump ")),64);if err!=nil||p.Jump<100||p.Jump>1200{return fmt.Errorf("line %d: jump must be 100..1200",n+1)}
  case strings.HasPrefix(line,"finish "):
   p.Finish,err=strconv.ParseFloat(strings.TrimSpace(strings.TrimPrefix(line,"finish ")),64);if err!=nil||p.Finish<500{return fmt.Errorf("line %d: finish distance must be at least 500",n+1)}
  case strings.HasPrefix(line,"spike "):
   if len(f)!=3{return fmt.Errorf("line %d: spike X Y",n+1)}
   o:=gameObstacle{Kind:"spike",W:38,H:38};o.X,err=strconv.ParseFloat(f[1],64);if err!=nil{return fmt.Errorf("line %d: invalid spike X",n+1)};o.Y,err=strconv.ParseFloat(f[2],64);if err!=nil{return fmt.Errorf("line %d: invalid spike Y",n+1)};p.Obstacles=append(p.Obstacles,o)
  case strings.HasPrefix(line,"block "):
   if len(f)!=5{return fmt.Errorf("line %d: block X Y WIDTH HEIGHT",n+1)}
   o:=gameObstacle{Kind:"block"};vals:=[]*float64{&o.X,&o.Y,&o.W,&o.H};for i,v:=range f[1:]{*vals[i],err=strconv.ParseFloat(v,64);if err!=nil||(i>=2&&*vals[i]<=0){return fmt.Errorf("line %d: invalid block dimensions",n+1)}};p.Obstacles=append(p.Obstacles,o)
  case strings.HasPrefix(line,"use "):
   lib:=strings.TrimSpace(strings.TrimPrefix(line,"use "))
   if lib!="Graphics2D"&&lib!="Graphics3D"&&lib!="Web"&&lib!="JavaScript"&&lib!="React"&&lib!="Game"{return fmt.Errorf("line %d: unknown library %q",n+1,lib)}
   if lib=="React"{p.React=true}
  default:return fmt.Errorf("line %d: unknown web instruction %q",n+1,line)
  }
 }
 if err=os.MkdirAll(filepath.Join(out,"src"),0755);err!=nil{return err}
 cfg,err:=json.MarshalIndent(p,"","  ");if err!=nil{return err}
 if err=os.WriteFile(filepath.Join(out,"src","game.json"),cfg,0644);err!=nil{return err}
 html:="<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>"+p.Title+"</title></head><body><main id=\"root\"></main><script type=\"module\" src=\"/src/main.js\"></script></body></html>"
 if err=os.WriteFile(filepath.Join(out,"index.html"),[]byte(html),0644);err!=nil{return err}
 app:="import project from './game.json';\nimport { startGame } from './engcode.js';\nstartGame(project, document.getElementById('root'));\n"
 if p.React {app="import React from 'react';\nimport { createRoot } from 'react-dom/client';\nimport project from './game.json';\nimport { GameView } from './engcode.js';\ncreateRoot(document.getElementById('root')).render(React.createElement(GameView,{project}));\n"}
 apiData,err:=json.Marshal(p.APIs);if err!=nil{return err}
 apiJS:=fmt.Sprintf(`export const apiCalls = %s;
export async function runAPIs(root) {
 const out=document.createElement('pre');
 out.style.cssText='white-space:pre-wrap;max-width:92vw;overflow-wrap:anywhere';
 root.append(out);
 for (const call of apiCalls) {
  try {
   const headers={Accept:'application/json, text/plain, */*'};
   const options={method:call.method,headers};
   if(call.body){headers['Content-Type']='application/json';options.body=call.body;}
   if(call.tokenEnv){const token=window.prompt('API token for '+call.tokenEnv);if(token)headers.Authorization='Bearer '+token;}
   const response=await fetch(call.url,options);
   out.textContent += '\\nHTTP '+response.status+'\\n'+await response.text();
  } catch(e) { out.textContent += '\\nAPI error: '+e.message+' (CORS/network policy may block this request)'; }
 }
}
`,string(apiData))
 if err=os.WriteFile(filepath.Join(out,"src","api.js"),[]byte(apiJS),0644);err!=nil{return err}
 app += "\nimport { runAPIs } from './api.js';\nrunAPIs(document.getElementById('root'));\n"
 if err=os.WriteFile(filepath.Join(out,"src","main.js"),[]byte(app),0644);err!=nil{return err}
 pkg:="{\"name\":\"engcode-web-game\",\"private\":true,\"type\":\"module\",\"scripts\":{\"dev\":\"vite --host 0.0.0.0\",\"build\":\"vite build\",\"preview\":\"vite preview --host 0.0.0.0\"},\"dependencies\":{\"vite\":\"^6.0.0\",\"react\":\"^18.3.1\",\"react-dom\":\"^18.3.1\"}}"
 if p.React {pkg="{\"name\":\"engcode-web-game\",\"private\":true,\"type\":\"module\",\"scripts\":{\"dev\":\"vite --host 0.0.0.0\",\"build\":\"vite build\",\"preview\":\"vite preview --host 0.0.0.0\"},\"dependencies\":{\"@vitejs/plugin-react\":\"^4.3.4\",\"vite\":\"^6.0.0\",\"react\":\"^18.3.1\",\"react-dom\":\"^18.3.1\"}}"}
 if err=os.WriteFile(filepath.Join(out,"package.json"),[]byte(pkg),0644);err!=nil{return err}
 vite:="import { defineConfig } from 'vite';\nexport default defineConfig({});\n"
 if p.React {vite="import { defineConfig } from 'vite';\nimport react from '@vitejs/plugin-react';\nexport default defineConfig({plugins:[react()]});\n"}
 if err=os.WriteFile(filepath.Join(out,"vite.config.js"),[]byte(vite),0644);err!=nil{return err}
 if err=os.WriteFile(filepath.Join(out,"src","engcode.js"),[]byte(webRuntime),0644);err!=nil{return err}
 return nil
}

const webRuntime = `import React, {useEffect,useRef} from 'react';

/* ENGCODE native browser runtime: custom Canvas2D + WebGL1 renderers. */
const style=document.createElement('style');
style.textContent='body{margin:0;background:#101322;color:#fff;font:16px system-ui}#root{min-height:100vh;display:grid;place-items:center}.eng-wrap{width:100%;display:grid;justify-items:center}.eng-canvas{display:block;width:min(96vw,960px);height:auto;max-height:78vh;border-radius:12px;box-shadow:0 18px 60px #0009;touch-action:none}.eng-caption{padding:9px;font-weight:700;letter-spacing:1.5px;text-align:center}';
document.head.append(style);

function createShader(gl,type,source){const sh=gl.createShader(type);gl.shaderSource(sh,source);gl.compileShader(sh);if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(sh));return sh}
function createWebGLRenderer(canvas,project){
 const gl=canvas.getContext('webgl',{antialias:true,alpha:false});if(!gl)throw new Error('WebGL is unavailable on this device');
 const vs=createShader(gl,gl.VERTEX_SHADER,'attribute vec3 p;uniform mat4 m;void main(){gl_Position=m*vec4(p,1.0);}');
 const fs=createShader(gl,gl.FRAGMENT_SHADER,'precision mediump float;uniform vec4 tint;void main(){gl_FragColor=tint;}');
 const program=gl.createProgram();gl.attachShader(program,vs);gl.attachShader(program,fs);gl.linkProgram(program);if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(program));
 gl.useProgram(program);const loc=gl.getAttribLocation(program,'p'),mat=gl.getUniformLocation(program,'m'),color=gl.getUniformLocation(program,'tint');
 const verts=new Float32Array([-1,-1,1,1,-1,1,1,1,1,-1,1,1,-1,-1,-1,-1,1,-1,1,1,-1,1,-1,-1]);
 const idx=new Uint16Array([0,1,2,0,2,3,4,5,6,4,6,7,0,4,7,0,7,1,3,2,6,3,6,5,1,7,6,1,6,2,0,3,5,0,5,4]);
 const vb=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,vb);gl.bufferData(gl.ARRAY_BUFFER,verts,gl.STATIC_DRAW);
 const ib=gl.createBuffer();gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,ib);gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,idx,gl.STATIC_DRAW);
 gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,3,gl.FLOAT,false,0,0);gl.enable(gl.DEPTH_TEST);
 function mat4(rx,ry,scale,tx,ty,tz){
  const c=Math.cos,s=Math.sin;const cx=c(rx),sx=s(rx),cy=c(ry),sy=s(ry);
  return new Float32Array([
   cy*scale, sx*sy*scale,-cx*sy*scale,0,
   0,cx*scale,sx*scale,0,
   sy*scale,-sx*cy*scale,cx*cy*scale,0,
   tx,ty,tz,1
  ]);
 }
 const objects=(project.shapes||[]).filter(o=>o.Kind==='cube');
 function frame(t){gl.viewport(0,0,canvas.width,canvas.height);gl.clearColor(.035,.045,.09,1);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);for(let i=0;i<objects.length;i++){const o=objects[i],a=t*.00045+i;gl.uniformMatrix4fv(mat,false,mat4(a*.7,a,0.38,o.X/500,o.Y/500,0));const hex=o.Color||'#46e6ca';const rgb=[1,3,5].map(k=>parseInt(hex.slice(k,k+2),16)/255);gl.uniform4f(color,rgb[0],rgb[1],rgb[2],1);gl.drawElements(gl.TRIANGLES,idx.length,gl.UNSIGNED_SHORT,0)}requestAnimationFrame(frame)}
 requestAnimationFrame(frame);
}
function makeStage(project){
 const wrap=document.createElement('div');wrap.className='eng-wrap';
 const canvas=document.createElement('canvas');canvas.className='eng-canvas';canvas.width=project.width||960;canvas.height=project.height||540;wrap.append(canvas);
 const ctx=canvas.getContext('2d');
 const objects=(project.shapes||[]).filter(o=>o.Kind==='rectangle');
 function draw(t){ctx.fillStyle=project.background||'#101322';ctx.fillRect(0,0,canvas.width,canvas.height);for(const o of objects){ctx.fillStyle=o.Color;ctx.fillRect(o.X,o.Y,o.W,o.H)}requestAnimationFrame(draw)}
 requestAnimationFrame(draw);return wrap;
}
function rhythmGame(p){
 const canvas=document.createElement('canvas'),ctx=canvas.getContext('2d');canvas.className='eng-canvas';canvas.width=p.width||960;canvas.height=p.height||540;
 const wrap=document.createElement('div');wrap.className='eng-wrap';wrap.append(canvas);
 const caption=document.createElement('div');caption.className='eng-caption';caption.textContent=(p.level||p.title)+'  •  TAP / SPACE TO JUMP';wrap.append(caption);
 const W=canvas.width,H=canvas.height,ground=p.ground||450,size=34,playerX=150,gravity=p.gravity||1900;
 let state='ready',worldX=0,y=ground-size,vy=0,score=0,rotation=0,last=0,grounded=true,buffer=0,coyote=0,deadTime=0;
 const obstacles=p.obstacles||[],speed=p.speed||370,finish=p.finish||3600;
 function restart(){worldX=0;y=ground-size;vy=0;score=0;rotation=0;grounded=true;coyote=.1;buffer=0;state='playing';last=0}
 function jump(){if(state!=='playing'){restart();return}buffer=.13}
 function control(e){if(e.code==='Space'||e.code==='ArrowUp'||e.code==='KeyW'){e.preventDefault();jump()}}
 window.addEventListener('keydown',control);
 canvas.addEventListener('pointerdown',e=>{e.preventDefault();jump()});
 function hitRect(a,b){return a.right>b.left&&a.left<b.right&&a.bottom>b.top&&a.top<b.bottom}
 function frame(now){
  const dt=Math.min(.033,(now-(last||now))/1000);last=now;
  if(state==='playing'){
   worldX+=speed*dt;score=worldX/10;buffer=Math.max(0,buffer-dt);coyote=Math.max(0,coyote-dt);
   if(grounded)coyote=.1;
   if(buffer>0&&coyote>0){vy=-(p.jump||700);grounded=false;coyote=0;buffer=0}
   const previousY=y;y+=vy*dt;vy+=gravity*dt;
   if(y>=ground-size){y=ground-size;vy=0;grounded=true}
   rotation+=dt*(grounded?0:7);
   const player={left:playerX+4,right:playerX+size-4,top:y+4,bottom:y+size-2};
   for(const o of obstacles){
    const ox=playerX+(o.X-worldX),top=ground-o.H;
    if(ox>playerX+canvas.width||ox+o.W<0)continue;
    let box;
    if(o.Kind==='spike')box={left:ox+7,right:ox+o.W-7,top:ground-o.H+12,bottom:ground};
    else box={left:ox+3,right:ox+o.W-3,top:top+3,bottom:ground};
    if(hitRect(player,box)){state='dead';deadTime=now;break}
   }
   if(worldX>=finish)state='won';
  }
  const bg=ctx.createLinearGradient(0,0,0,H);bg.addColorStop(0,'#101735');bg.addColorStop(1,'#29134d');ctx.fillStyle=bg;ctx.fillRect(0,0,W,H);
  ctx.strokeStyle='#ffffff12';ctx.lineWidth=1;for(let gx=-(worldX%48);gx<W;gx+=48){ctx.beginPath();ctx.moveTo(gx,0);ctx.lineTo(gx,H);ctx.stroke()}for(let gy=0;gy<H;gy+=48){ctx.beginPath();ctx.moveTo(0,gy);ctx.lineTo(W,gy);ctx.stroke()}
  ctx.fillStyle='#111827';ctx.fillRect(0,ground,W,H-ground);ctx.fillStyle='#39f5c5';ctx.fillRect(0,ground,W,4);
  for(const o of obstacles){const ox=playerX+(o.X-worldX);if(ox<-100||ox>W+100)continue;ctx.save();if(o.Kind==='spike'){ctx.fillStyle='#ff4f8b';ctx.shadowColor='#ff3e91';ctx.shadowBlur=15;ctx.beginPath();ctx.moveTo(ox,ground);ctx.lineTo(ox+o.W/2,ground-o.H);ctx.lineTo(ox+o.W,ground);ctx.closePath();ctx.fill()}else{ctx.fillStyle='#8c65ff';ctx.shadowColor='#8c65ff';ctx.shadowBlur=12;ctx.fillRect(ox,ground-o.H,o.W,o.H);ctx.strokeStyle='#e2d7ff';ctx.strokeRect(ox,ground-o.H,o.W,o.H)}ctx.restore()}
  ctx.save();ctx.translate(playerX+size/2,y+size/2);ctx.rotate(rotation);ctx.shadowColor='#36f6ce';ctx.shadowBlur=22;ctx.fillStyle='#36f6ce';ctx.fillRect(-size/2,-size/2,size,size);ctx.shadowBlur=0;ctx.strokeStyle='#eaffff';ctx.lineWidth=3;ctx.strokeRect(-size/2+5,-size/2+5,size-10,size-10);ctx.restore();
  ctx.fillStyle='#fff';ctx.font='bold 22px system-ui';ctx.fillText(Math.floor(score)+' m',22,36);ctx.fillStyle='#ffffff22';ctx.fillRect(22,52,W-44,8);ctx.fillStyle='#39f5c5';ctx.fillRect(22,52,(W-44)*Math.min(1,worldX/finish),8);
  if(state!=='playing'){ctx.fillStyle='#080b1dcc';ctx.fillRect(0,0,W,H);ctx.textAlign='center';ctx.fillStyle='#fff';ctx.font='bold 38px system-ui';ctx.fillText(state==='won'?'LEVEL COMPLETE':state==='dead'?'CRASHED':p.title,W/2,H/2-14);ctx.font='18px system-ui';ctx.fillStyle='#a9ffe9';ctx.fillText(state==='ready'?'Tap or press SPACE to start':state==='dead'?'Tap or press SPACE to retry':'Tap or press SPACE to play again',W/2,H/2+28);ctx.textAlign='left'}
  requestAnimationFrame(frame);
 }
 requestAnimationFrame(frame);return wrap;
}
function scene(project){
 if(project.mode==='rhythm')return rhythmGame(project);
 const has3D=(project.shapes||[]).some(o=>o.Kind==='cube');
 if(has3D){
  const wrap=document.createElement('div');wrap.className='eng-wrap';
  const layer=document.createElement('div');layer.style.cssText='position:relative;width:min(96vw,960px);aspect-ratio:16/9;max-height:78vh';
  const c=document.createElement('canvas');c.width=project.width||960;c.height=project.height||540;c.style.cssText='position:absolute;inset:0;width:100%;height:100%';
  const overlay=document.createElement('canvas');overlay.width=c.width;overlay.height=c.height;overlay.style.cssText='position:absolute;inset:0;width:100%;height:100%;pointer-events:none';
  layer.append(c,overlay);wrap.append(layer);
  try{createWebGLRenderer(c,project)}catch(e){const msg=document.createElement('p');msg.textContent='ENGCODE 3D renderer: '+e.message;wrap.append(msg)}
  const ctx=overlay.getContext('2d');ctx.clearRect(0,0,overlay.width,overlay.height);
  for(const o of (project.shapes||[]).filter(o=>o.Kind==='rectangle')){ctx.fillStyle=o.Color;ctx.fillRect(o.X,o.Y,o.W,o.H)}
  return wrap;
 }
 return makeStage(project);
}
export function GameView({project}){const ref=useRef(null);useEffect(()=>{ref.current.replaceChildren(scene(project));},[project]);return React.createElement('section',{ref});}
export function startGame(project,root){document.title=project.title;root.replaceChildren();root.append(scene(project));}
`;
