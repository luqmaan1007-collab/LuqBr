package main

import (
 "encoding/json"
 "fmt"
 "os"
 "path/filepath"
 "strconv"
 "strings"
)

type webProject struct {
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
 Ground float64 `json:"ground"`
 Jump float64 `json:"jump"`
 Finish float64 `json:"finish"`
 Obstacles []gameObstacle `json:"obstacles"`
}
type gameObstacle struct { Kind string; X,Y,W,H float64 }
type webShape struct { Kind string; Name string; Color string; X,Y,W,H float64 }
type webKey struct { Key string; Action string; Target string; Amount float64 }

func buildWeb(source,out string) error {
 data,err:=os.ReadFile(source);if err!=nil{return err}
 p:=webProject{Title:"ENGCODE Web Game",Width:960,Height:540,Background:"#101820",Speed:360,Ground:440,Jump:680,Finish:2400}
 for n,line:=range strings.Split(string(data),"\n") {
  line=strings.TrimSpace(line);if line==""||strings.HasPrefix(line,"#"){continue}
  f:=strings.Fields(line)
  switch {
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
   o:=gameObstacle{Kind:"block"};vals:=[]*float64{&o.X,&o.Y,&o.W,&o.H};for i,v:=range f[1:]{*vals[i],err=strconv.ParseFloat(v,64);if err!=nil||*vals[i]<=0{return fmt.Errorf("line %d: invalid block dimensions",n+1)}};p.Obstacles=append(p.Obstacles,o)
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
const css=document.createElement('style');
css.textContent='body{margin:0;background:#101820;color:white;font:16px system-ui}#root{min-height:100vh;display:grid;place-items:center}.eng-stage{position:relative;overflow:hidden;perspective:900px}.eng-2d{position:absolute}.eng-3d{position:absolute;transform-style:preserve-3d;animation:eng-spin 7s linear infinite}.eng-3d i{position:absolute;inset:0;opacity:.92;border:1px solid #fff8}.eng-3d i:nth-child(1){transform:translateZ(35px)}.eng-3d i:nth-child(2){transform:rotateY(180deg) translateZ(35px)}.eng-3d i:nth-child(3){transform:rotateY(90deg) translateZ(35px)}.eng-3d i:nth-child(4){transform:rotateY(-90deg) translateZ(35px)}.eng-3d i:nth-child(5){transform:rotateX(90deg) translateZ(35px)}.eng-3d i:nth-child(6){transform:rotateX(-90deg) translateZ(35px)}@keyframes eng-spin{to{transform:rotateX(360deg) rotateY(360deg)}}';
document.head.append(css);
function rhythmGame(p){
 const c=document.createElement('canvas'),ctx=c.getContext('2d');c.width=p.width;c.height=p.height;c.style.width='min(96vw,'+p.width+'px)';c.style.height='auto';c.style.maxHeight='78vh';c.style.touchAction='none';c.style.borderRadius='14px';c.style.boxShadow='0 18px 60px #0009';
 const wrap=document.createElement('div');wrap.style.position='relative';wrap.append(c);
 const label=document.createElement('div');label.style.cssText='text-align:center;padding:8px;font-weight:700;letter-spacing:2px';label.textContent=(p.level||p.title)+' • TAP / SPACE TO JUMP';wrap.append(label);
 let state='ready',x=0,y=0,vy=0,score=0,last=0,rotation=0;const size=34,ground=p.ground||440,finish=p.finish||2400;
 function reset(){x=0;y=ground-size;vy=0;score=0;rotation=0;state='playing';last=0}
 function action(){if(state==='ready'||state==='dead'||state==='won'){reset();return}if(y>=ground-size-1)vy=-(p.jump||680)}
 c.addEventListener('pointerdown',e=>{e.preventDefault();action()});
 window.addEventListener('keydown',e=>{if(e.code==='Space'||e.code==='ArrowUp'||e.code==='KeyW'){e.preventDefault();action()}});
 const obstacles=p.obstacles||[];
 function draw(){
  const w=c.width,h=c.height,g=ctx.createLinearGradient(0,0,0,h);g.addColorStop(0,'#101735');g.addColorStop(1,'#25134b');ctx.fillStyle=g;ctx.fillRect(0,0,w,h);
  ctx.strokeStyle='#ffffff12';for(let gx=0;gx<w;gx+=48){ctx.beginPath();ctx.moveTo(gx,0);ctx.lineTo(gx,h);ctx.stroke()}for(let gy=0;gy<h;gy+=48){ctx.beginPath();ctx.moveTo(0,gy);ctx.lineTo(w,gy);ctx.stroke()}
  ctx.fillStyle='#111827';ctx.fillRect(0,ground,w,h-ground);ctx.fillStyle='#39f5c5';ctx.fillRect(0,ground,w,4);
  const camera=Math.max(0,x-150);for(const o of obstacles){const ox=o.X-camera;if(ox<-80||ox>w+80)continue;ctx.save();if(o.Kind==='spike'){ctx.fillStyle='#ff4f8b';ctx.shadowColor='#ff3e91';ctx.shadowBlur=15;ctx.beginPath();ctx.moveTo(ox,ground);ctx.lineTo(ox+o.W/2,ground-o.H);ctx.lineTo(ox+o.W,ground);ctx.closePath();ctx.fill()}else{ctx.fillStyle='#8c65ff';ctx.shadowColor='#8c65ff';ctx.shadowBlur=12;ctx.fillRect(ox,ground-o.H,o.W,o.H);ctx.strokeStyle='#d9ccff';ctx.strokeRect(ox,ground-o.H,o.W,o.H)}ctx.restore()}
  ctx.save();ctx.translate(150+size/2,y+size/2);ctx.rotate(rotation);ctx.shadowColor='#36f6ce';ctx.shadowBlur=22;ctx.fillStyle='#36f6ce';ctx.fillRect(-size/2,-size/2,size,size);ctx.shadowBlur=0;ctx.strokeStyle='#eaffff';ctx.lineWidth=3;ctx.strokeRect(-size/2+5,-size/2+5,size-10,size-10);ctx.restore();
  ctx.fillStyle='#fff';ctx.font='bold 22px system-ui';ctx.fillText(Math.floor(score)+' m',22,36);ctx.fillStyle='#ffffff22';ctx.fillRect(22,52,w-44,8);ctx.fillStyle='#39f5c5';ctx.fillRect(22,52,(w-44)*Math.min(1,x/finish),8);
  if(state!=='playing'){ctx.fillStyle='#080b1dcc';ctx.fillRect(0,0,w,h);ctx.textAlign='center';ctx.fillStyle='#fff';ctx.font='bold 38px system-ui';ctx.fillText(state==='won'?'LEVEL COMPLETE!':state==='dead'?'TRY AGAIN':'PULSE RUNNER',w/2,h/2-12);ctx.font='18px system-ui';ctx.fillStyle='#a9ffe9';ctx.fillText(state==='ready'?'Tap or press SPACE to start':state==='dead'?'Tap or press SPACE to restart':'Tap or press SPACE to play again',w/2,h/2+28);ctx.textAlign='left'}
 }
 function frame(t){const dt=Math.min(.032,(t-(last||t))/1000);last=t;if(state==='playing'){x+=p.speed*dt;score=x/10;y+=vy*dt;vy+=1900*dt;if(y>ground-size){y=ground-size;vy=0}rotation+=dt*7;const player={left:150,top:y+5,right:150+size-5,bottom:y+size-4};for(const o of obstacles){const ox=o.X-x+150,top=ground-o.H;if(player.right>ox+5&&player.left<ox+o.W-5&&player.bottom>top+5&&player.top<ground-1){state='dead';break}}if(x>=finish)state='won'}draw();requestAnimationFrame(frame)}
 requestAnimationFrame(frame);return wrap;
}
function scene(project){
 if(project.mode==='rhythm') return rhythmGame(project);
 const stage=document.createElement('div');stage.className='eng-stage';stage.style.width='min(96vw,'+project.width+'px)';stage.style.height='min(75vh,'+project.height+'px)';stage.style.background=project.background;
 const objects={};
 for(const s of project.shapes||[]){
  const el=document.createElement('div');objects[s.Name]=el;
  if(s.Kind==='rectangle'){el.className='eng-2d';el.style.left=s.X+'px';el.style.top=s.Y+'px';el.style.width=s.W+'px';el.style.height=s.H+'px';el.style.background=s.Color;}
  else {el.className='eng-3d';el.style.left='calc(50% + '+s.X+'px)';el.style.top='calc(50% + '+s.Y+'px)';el.style.width='70px';el.style.height='70px';el.style.margin='-35px';for(let i=0;i<6;i++){const face=document.createElement('i');face.style.background=s.Color;el.append(face);}}
  stage.append(el);
 }
 window.addEventListener('keydown',e=>{for(const k of project.keys||[])if(e.key===k.Key&&objects[k.Target]){const el=objects[k.Target];el.style.left=(parseFloat(el.style.left)||0)+k.Amount+'px';}});
 return stage;
}
export function GameView({project}){const ref=useRef(null);useEffect(()=>{ref.current.replaceChildren(scene(project));},[project]);return React.createElement('section',null,React.createElement('h1',null,project.title),React.createElement('div',{ref}));}
export function startGame(project,root){document.title=project.title;root.replaceChildren();const h=document.createElement('h1');h.textContent=project.title;root.append(h,scene(project));}
`;
