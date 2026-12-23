package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

type horrorModel struct {
	Name string `json:"name"`
	URL string `json:"url"`
	X float64 `json:"x"`
	Y float64 `json:"y"`
	Z float64 `json:"z"`
	Scale float64 `json:"scale"`
}
type horrorPoint struct { X float64 `json:"x"`; Y float64 `json:"y"`; Z float64 `json:"z"` }
type horrorWall struct { X float64 `json:"x"`; Y float64 `json:"y"`; Z float64 `json:"z"`; W float64 `json:"w"`; H float64 `json:"h"`; D float64 `json:"d"`; Color string `json:"color"` }
type horrorConfig struct {
	Title string `json:"title"`
	Width int `json:"width"`
	Height int `json:"height"`
	Fog string `json:"fog"`
	Speed float64 `json:"speed"`
	Spawn horrorPoint `json:"spawn"`
	Models []horrorModel `json:"models"`
	Shards []horrorPoint `json:"shards"`
	Walls []horrorWall `json:"walls"`
	Exit horrorPoint `json:"exit"`
	Objective string `json:"objective"`
	Multiplayer bool `json:"multiplayer"`
	MaxPlayers int `json:"maxPlayers"`
	Room string `json:"room"`
}

func buildHorrorWeb(source, out string) error {
	data, err := os.ReadFile(source)
	if err != nil { return err }
	p := horrorConfig{Title:"THE LAST LIGHT", Width:1280, Height:720, Fog:"#11151d", Speed:4.2, Spawn:horrorPoint{Y:1.7,Z:9}, Exit:horrorPoint{Z:-39}, Objective:"Find all three lantern fragments, then reach the gate."}
	for lineNo, raw := range strings.Split(string(data), "\n") {
		line := strings.TrimSpace(raw)
		if line == "" || strings.HasPrefix(line, "#") { continue }
		f := strings.Fields(line)
		number := func(index int) (float64,error) { if index >= len(f) { return 0,fmt.Errorf("line %d: missing number",lineNo+1) }; v,e:=strconv.ParseFloat(f[index],64); if e!=nil{return 0,fmt.Errorf("line %d: invalid number %q",lineNo+1,f[index])}; return v,nil }
		switch {
		case strings.HasPrefix(line,"use "):
			lib:=strings.TrimSpace(strings.TrimPrefix(line,"use "))
			if lib!="Web" && lib!="Graphics3D" && lib!="Game" { return fmt.Errorf("line %d: unsupported horror-game library %q",lineNo+1,lib) }
		case strings.HasPrefix(line,"window "):
			v,e:=strconv.Unquote(strings.TrimSpace(strings.TrimPrefix(line,"window ")));if e!=nil{return fmt.Errorf("line %d: window title must be quoted",lineNo+1)};p.Title=v
		case strings.HasPrefix(line,"canvas "):
			if len(f)!=3{return fmt.Errorf("line %d: canvas WIDTH HEIGHT",lineNo+1)}
			w,e:=strconv.Atoi(f[1]);if e!=nil{return fmt.Errorf("line %d: invalid canvas width",lineNo+1)}
			h,e:=strconv.Atoi(f[2]);if e!=nil{return fmt.Errorf("line %d: invalid canvas height",lineNo+1)}
			if w<320||w>4096||h<240||h>4096{return fmt.Errorf("line %d: canvas dimensions out of range",lineNo+1)}
			p.Width,p.Height=w,h
		case strings.HasPrefix(line,"game "):
			if line!="game first person horror"{return fmt.Errorf("line %d: expected game first person horror",lineNo+1)}
		case strings.HasPrefix(line,"fog "):
			p.Fog=strings.TrimSpace(strings.TrimPrefix(line,"fog "))
		case strings.HasPrefix(line,"speed "):
			v,e:=number(1);if e!=nil||v<1||v>12{return fmt.Errorf("line %d: speed must be 1..12",lineNo+1)};p.Speed=v
		case strings.HasPrefix(line,"spawn "):
			if len(f)!=4{return fmt.Errorf("line %d: spawn X Y Z",lineNo+1)}
			v:=[]*float64{&p.Spawn.X,&p.Spawn.Y,&p.Spawn.Z};for i:=range v{n,e:=number(i+1);if e!=nil{return e};*v[i]=n}
		case strings.HasPrefix(line,"model "):
			if len(f)!=7{return fmt.Errorf("line %d: model NAME \"URL\" X Y Z SCALE",lineNo+1)}
			url,e:=strconv.Unquote(f[2]);if e!=nil||!(strings.HasPrefix(url,"https://")||strings.HasPrefix(url,"./")){return fmt.Errorf("line %d: model URL must be HTTPS or a local relative path",lineNo+1)}
			m:=horrorModel{Name:f[1],URL:url};vals:=[]*float64{&m.X,&m.Y,&m.Z,&m.Scale};for i:=range vals{n,e:=number(i+3);if e!=nil{return e};*vals[i]=n};if m.Scale<=0||m.Scale>20{return fmt.Errorf("line %d: model scale must be 0..20",lineNo+1)};p.Models=append(p.Models,m)
		case strings.HasPrefix(line,"shard "):
			if len(f)!=4{return fmt.Errorf("line %d: shard X Y Z",lineNo+1)}
			pt:=horrorPoint{};vals:=[]*float64{&pt.X,&pt.Y,&pt.Z};for i:=range vals{n,e:=number(i+1);if e!=nil{return e};*vals[i]=n};p.Shards=append(p.Shards,pt)
		case strings.HasPrefix(line,"wall "):
			if len(f)!=8{return fmt.Errorf("line %d: wall X Y Z WIDTH HEIGHT DEPTH COLOR",lineNo+1)}
			w:=horrorWall{Color:f[7]};vals:=[]*float64{&w.X,&w.Y,&w.Z,&w.W,&w.H,&w.D};for i:=range vals{n,e:=number(i+1);if e!=nil{return e};*vals[i]=n};if w.W<=0||w.H<=0||w.D<=0{return fmt.Errorf("line %d: wall dimensions must be positive",lineNo+1)};p.Walls=append(p.Walls,w)
		case strings.HasPrefix(line,"exit "):
			if len(f)!=4{return fmt.Errorf("line %d: exit X Y Z",lineNo+1)}
			vals:=[]*float64{&p.Exit.X,&p.Exit.Y,&p.Exit.Z};for i:=range vals{n,e:=number(i+1);if e!=nil{return e};*vals[i]=n}
		case strings.HasPrefix(line,"objective "):
			v,e:=strconv.Unquote(strings.TrimSpace(strings.TrimPrefix(line,"objective ")));if e!=nil{return fmt.Errorf("line %d: objective text must be quoted",lineNo+1)};p.Objective=v
		case strings.HasPrefix(line,"multiplayer "):
			if len(f)!=2{return fmt.Errorf("line %d: multiplayer MAX_PLAYERS",lineNo+1)}
			n,e:=strconv.Atoi(f[1]);if e!=nil||n<2||n>8{return fmt.Errorf("line %d: multiplayer max players must be 2..8",lineNo+1)};p.Multiplayer=true;p.MaxPlayers=n
		case strings.HasPrefix(line,"room "):
			v,e:=strconv.Unquote(strings.TrimSpace(strings.TrimPrefix(line,"room ")));if e!=nil||len(v)<3||len(v)>32{return fmt.Errorf("line %d: room must be quoted and 3..32 characters",lineNo+1)};p.Room=v
		default:return fmt.Errorf("line %d: unknown horror-game instruction %q",lineNo+1,line)
		}
	}
	if len(p.Shards)<1{return fmt.Errorf("horror game needs at least one shard")}
	if err=os.MkdirAll(filepath.Join(out,"src"),0755);err!=nil{return err}
	cfg,err:=json.MarshalIndent(p,"","  ");if err!=nil{return err}
	if err=os.WriteFile(filepath.Join(out,"src","game.json"),cfg,0644);err!=nil{return err}
	html:="<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no\"><meta name=\"theme-color\" content=\"#090c12\"><title>"+p.Title+"</title></head><body><main id=\"root\"></main><script type=\"module\" src=\"/src/main.js\"></script></body></html>"
	if err=os.WriteFile(filepath.Join(out,"index.html"),[]byte(html),0644);err!=nil{return err}
	app:="import project from './game.json';\nconst root=document.getElementById('root');\nfunction showError(error){\n console.error('THE LAST LIGHT startup failed at '+(window.__lastLightStage||'unknown stage'),error);\n root.innerHTML='<main style=\"min-height:100vh;display:grid;place-items:center;background:#080b10;color:#eee;font:16px system-ui;padding:24px;text-align:center\"><section><h1>THE LAST LIGHT COULD NOT START</h1><p>The game encountered a startup error. Reload the page after checking your connection and browser graphics support.</p><pre style=\"white-space:pre-wrap;color:#ffb6a8;text-align:left;max-width:760px\"></pre></section></main>';\n root.querySelector('pre').textContent='Startup stage: '+(window.__lastLightStage||'unknown')+'\\n'+String(error&&error.stack||error);\n}\nvoid (async()=>{\n try { const game=await import('./horror.js'); game.startHorror(project,root); }\n catch(error) { showError(error); }\n})();\nwindow.addEventListener('error',event=>showError(event.error||event.message));\nwindow.addEventListener('unhandledrejection',event=>showError(event.reason));\n";
	if err=os.WriteFile(filepath.Join(out,"src","main.js"),[]byte(app),0644);err!=nil{return err}
	pkg:="{\"name\":\"engcode-horror-game\",\"private\":true,\"type\":\"module\",\"scripts\":{\"dev\":\"vite --host 0.0.0.0\",\"build\":\"vite build\",\"preview\":\"vite preview --host 0.0.0.0\"},\"dependencies\":{\"three\":\"^0.180.0\",\"trystero\":\"^0.21.5\",\"vite\":\"^6.0.0\"}}"
	if err=os.WriteFile(filepath.Join(out,"package.json"),[]byte(pkg),0644);err!=nil{return err}
	vite:="import { defineConfig } from 'vite';\nexport default defineConfig({});\n"
	if err=os.WriteFile(filepath.Join(out,"vite.config.js"),[]byte(vite),0644);err!=nil{return err}
	if err=os.WriteFile(filepath.Join(out,"src","horror.js"),[]byte(horrorRuntime),0644);err!=nil{return err}
	return nil
}

const horrorRuntime = `import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { joinRoom } from 'trystero/mqtt';

const css = document.createElement('style');
css.textContent = "*{box-sizing:border-box}html,body,#root{margin:0;width:100%;height:100%;overflow:hidden;background:#080b10;color:#e8e4dc;font-family:Georgia,serif} #root{position:relative}.game{position:absolute;inset:0}.game canvas{display:block;width:100%;height:100%;touch-action:none} .hud{position:absolute;inset:0;pointer-events:none;padding:18px;display:flex;flex-direction:column;justify-content:space-between;text-shadow:0 2px 8px #000} .top{display:flex;justify-content:space-between;gap:12px;font:12px system-ui;letter-spacing:2px;text-transform:uppercase}.objective{max-width:320px;color:#d9d2c3} .cross{position:absolute;left:50%;top:50%;width:7px;height:7px;border:1px solid #e8dfc7;border-radius:50%;opacity:.7;transform:translate(-50%,-50%)} .bottom{display:flex;justify-content:space-between;align-items:end;font:12px system-ui;letter-spacing:1px;color:#e5d9bd} .overlay{position:absolute;inset:0;background:radial-gradient(ellipse,#151b22dd,#030508f5);display:grid;place-items:center;padding:24px;text-align:center} .panel{max-width:560px}.eyebrow{font:11px system-ui;letter-spacing:5px;color:#b9a477}.panel h1{font-size:clamp(38px,8vw,76px);font-weight:normal;letter-spacing:5px;margin:16px 0;color:#e9e1d0}.panel p{font:15px/1.7 system-ui;color:#b8b7b2}.panel button{pointer-events:auto;background:#b89a65;color:#111;border:0;padding:14px 28px;font: bold 12px system-ui;letter-spacing:3px;margin-top:18px;cursor:pointer} .touch{position:absolute;bottom:22px;left:20px;display:none;gap:8px;pointer-events:auto}.touch button{width:54px;height:54px;border:1px solid #d5c69b66;background:#10151a99;color:#fff;border-radius:50%;font:16px system-ui;touch-action:none}.scare{position:absolute;inset:0;z-index:12;display:none;place-items:center;background:radial-gradient(circle,#3b0808 0%,#090000 62%,#000 100%);pointer-events:none}.scare.show{display:grid;animation:scareflash .11s steps(2,end) 8}.scare svg{width:min(78vw,560px);height:min(78vh,560px);filter:drop-shadow(0 0 34px #ff1717);transform:scale(1.12)}@keyframes scareflash{0%,100%{opacity:1}50%{opacity:.55}} @media(pointer:coarse){.touch{display:grid;grid-template-columns:repeat(3,54px);grid-template-rows:repeat(2,54px)}.touch button:nth-child(1){grid-column:2}.touch button:nth-child(2){grid-column:1;grid-row:2}.touch button:nth-child(3){grid-column:2;grid-row:2}.touch button:nth-child(4){grid-column:3;grid-row:2}}";
document.head.appendChild(css);

export function startHorror(p, root) {
 p=p||{};
 p.spawn=p.spawn||{x:0,y:1.7,z:9};
 p.exit=p.exit||{x:0,y:0,z:-39};
 p.shards=Array.isArray(p.shards)?p.shards:[];
 p.models=Array.isArray(p.models)?p.models:[];
 p.walls=Array.isArray(p.walls)?p.walls:[];
 const point=(v,fallback={x:0,y:0,z:0})=>({x:Number.isFinite(v?.x)?v.x:fallback.x,y:Number.isFinite(v?.y)?v.y:fallback.y,z:Number.isFinite(v?.z)?v.z:fallback.z});
 p.spawn=point(p.spawn,{x:0,y:1.7,z:9});
 p.exit=point(p.exit,{x:0,y:0,z:-39});
 p.shards=p.shards.map(v=>point(v,{x:0,y:1.1,z:-8}));
 window.__lastLightStage='scene creation';
 const wrap=document.createElement('div');wrap.className='game';root.append(wrap);
 const scene=new THREE.Scene();scene.background=new THREE.Color(p.fog||'#11151d');scene.fog=new THREE.FogExp2(p.fog||'#11151d',.026);
 window.__lastLightStage='camera creation';
 const camera=new THREE.PerspectiveCamera(76,innerWidth/innerHeight,.08,180);camera.position.set(p.spawn.x,p.spawn.y,p.spawn.z);
 let renderer;
 window.__lastLightStage='WebGL renderer creation';
 try {
  renderer=new THREE.WebGLRenderer({antialias:false,powerPreference:'low-power',failIfMajorPerformanceCaveat:false});
  renderer.setPixelRatio(Math.min(devicePixelRatio||1,1.25));
  renderer.setSize(innerWidth,innerHeight);
  renderer.shadowMap.enabled=false;
  renderer.outputColorSpace=THREE.SRGBColorSpace;
  wrap.append(renderer.domElement);
 } catch(error) {
  console.error('THE LAST LIGHT could not create a WebGL renderer',error);
  wrap.innerHTML='<div class="overlay"><div class="panel"><div class="eyebrow">GRAPHICS INITIALISATION</div><h1>3D NOT AVAILABLE</h1><p>This browser could not start WebGL graphics. Update your browser, enable hardware acceleration, and reload the game.</p><p style="font-size:11px;opacity:.65">Renderer error: '+String(error&&error.message||error)+'</p></div></div>';
  return wrap;
 }
 window.__lastLightStage='lighting setup';
 window.__lastLightStage='HemisphereLight constructor';
 scene.add(new THREE.HemisphereLight(0x8995a2,0x15120e,.42));
 window.__lastLightStage='DirectionalLight constructor';
 const moon=new THREE.DirectionalLight(0x9caecb,.62);moon.position.set(-12,22,8);moon.castShadow=true;moon.shadow.mapSize.set(1024,1024);scene.add(moon);
 window.__lastLightStage='SpotLight constructor';
 const torch=new THREE.SpotLight(0xffe6bb,42,23,Math.PI/7,.48,1.3);torch.position.copy(camera.position);torch.target.position.set(0,0,-1);camera.add(torch);camera.add(torch.target);scene.add(camera);
 window.__lastLightStage='ground and path setup';
 window.__lastLightStage='ground PlaneGeometry and Mesh constructor';
 const ground=new THREE.Mesh(new THREE.PlaneGeometry(110,110),new THREE.MeshStandardMaterial({color:0x242821,roughness:1}));ground.rotation.x=-Math.PI/2;ground.position.y=0;ground.receiveShadow=true;scene.add(ground);
 window.__lastLightStage='path PlaneGeometry and Mesh constructor';
 const path=new THREE.Mesh(new THREE.PlaneGeometry(4.4,100),new THREE.MeshStandardMaterial({color:0x39362f,roughness:1}));path.rotation.x=-Math.PI/2;path.position.set(0,.012,-20);scene.add(path);
 window.__lastLightStage='graveyard environment setup';
 const wallMat=c=>new THREE.MeshStandardMaterial({color:c||'#353a3a',roughness:.96});
 window.__lastLightStage='custom wall BoxGeometry and Mesh constructor';
 for(const w of (p.walls||[])){const m=new THREE.Mesh(new THREE.BoxGeometry(w.w,w.h,w.d),wallMat(w.color));m.position.set(w.x,w.y+w.h/2,w.z);m.castShadow=true;m.receiveShadow=true;scene.add(m)}
 window.__lastLightStage='graveyard grave geometry';
 function grave(x,z){const g=new THREE.Group();const stone=new THREE.Mesh(new THREE.BoxGeometry(.8,.95,.18),new THREE.MeshStandardMaterial({color:0x51534d,roughness:1}));stone.position.y=.48;stone.castShadow=true;g.add(stone);const cap=new THREE.Mesh(new THREE.BoxGeometry(.82,.18,.2),wallMat('#66665d'));cap.position.y=.98;g.add(cap);g.position.set(x,0,z);scene.add(g)}
 for(let i=0;i<24;i++){const z=-3-(i%12)*3.1;const side=i%2?1:-1;grave(side*(3.4+(i%3)*1.5),z)}
 window.__lastLightStage='tree geometry';
 function tree(x,z,s=1){const group=new THREE.Group();const trunk=new THREE.Mesh(new THREE.CylinderGeometry(.13*s,.24*s,3.8*s,6),wallMat('#29251f'));trunk.position.y=1.9*s;trunk.castShadow=true;group.add(trunk);for(let i=0;i<4;i++){const b=new THREE.Mesh(new THREE.CylinderGeometry(.035*s,.11*s,2.1*s,5),wallMat('#29251f'));b.position.set((i-1.5)*.24*s,3.15*s,-.1*s);b.rotation.z=(i-1.5)*-.42;b.castShadow=true;group.add(b)}group.position.set(x,0,z);scene.add(group)}
 for(let i=0;i<18;i++){tree((i%2?1:-1)*(8+(i%4)*2),-i*3.1-2,.8+(i%3)*.18)}
 window.__lastLightStage='gate setup';
 window.__lastLightStage='gate geometry';
 const gate=new THREE.Group();const gateMat=wallMat('#5c5547');for(const x of [-2,2]){const post=new THREE.Mesh(new THREE.BoxGeometry(.35,3.5,.4),gateMat);post.position.set(x,1.75,0);gate.add(post)}const lintel=new THREE.Mesh(new THREE.BoxGeometry(4.4,.35,.45),gateMat);lintel.position.y=3.45;gate.add(lintel);for(let x=-1.5;x<=1.51;x+=.5){const bar=new THREE.Mesh(new THREE.BoxGeometry(.09,2.8,.12),wallMat('#302d2a'));bar.position.set(x,1.4,0);gate.add(bar)}gate.position.set(p.exit.x,0,p.exit.z);scene.add(gate);
 window.__lastLightStage='GLTF model loader setup';
 window.__lastLightStage='GLTFLoader constructor';
 const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);const loaded=[];
 for(const a of (p.models||[])){loader.load(a.url,g=>{const model=g.scene;model.position.set(a.x,a.y,a.z);model.scale.setScalar(a.scale);model.traverse(o=>{if(o.isMesh){o.castShadow=true;o.receiveShadow=true}});scene.add(model);loaded.push({name:a.name,model,mixer:g.animations.length?new THREE.AnimationMixer(model):null,clips:g.animations||[]});if(loaded.at(-1).mixer&&g.animations.length)loaded.at(-1).mixer.clipAction(g.animations[0]).play()},undefined,err=>console.warn('Could not load model '+a.name,err))}
 window.__lastLightStage='fragment setup';
 window.__lastLightStage='shard setup';
 const shards=[];for(const pos of p.shards){
  window.__lastLightStage='shard: Group constructor';const group=new THREE.Group();
  window.__lastLightStage='shard: OctahedronGeometry constructor';const crystalGeometry=new THREE.OctahedronGeometry(.22,0);
  window.__lastLightStage='shard: crystal material constructor';const crystalMaterial=new THREE.MeshStandardMaterial({color:0xffd98b,emissive:0xffa52d,emissiveIntensity:2.2,roughness:.24});
  window.__lastLightStage='shard: crystal Mesh constructor';const crystal=new THREE.Mesh(crystalGeometry,crystalMaterial);group.add(crystal);
  window.__lastLightStage='shard: PointLight constructor';const glow=new THREE.PointLight(0xffb84d,2.1,4);group.add(glow);
  window.__lastLightStage='shard: position assignment';group.position.set(pos.x,pos.y,pos.z);scene.add(group);shards.push({group,taken:false})
 }
 window.__lastLightStage='HUD and controls setup';
 let yaw=0,pitch=0,started=false,ended=false,won=false,keys={},touchKeys={},collected=0,last=0,elapsed=0,ghost=null,nextScareAt=18+Math.random()*12,scareBusy=false;
 let networkRoom=null,sendNetworkState=null,lastNetworkSend=0;const remotePlayers=new Map();
 window.__lastLightStage='HUD DOM creation';
 const hud=document.createElement('div');hud.className='hud';hud.innerHTML='<div class="top"><div class="objective"></div><div class="count">FRAGMENTS 0 / '+shards.length+'</div></div><div class="cross"></div><div class="bottom"><span class="hint">WASD / ARROWS · MOUSE TO LOOK</span><span class="clock">THE GROUNDS ARE QUIET</span></div>';wrap.append(hud);
 const objective=hud.querySelector('.objective');objective.textContent=p.objective;
 const overlay=document.createElement('div');overlay.className='overlay';overlay.innerHTML='<div class="panel"><div class="eyebrow">CO-OP SURVIVAL · TRUST NO ECHO</div><h1>'+p.title+'</h1><p>Find the power cells, restore the exit and stay together. Something is moving in the dark.</p>'+(p.multiplayer?'<p>Share this room code with your team. Everyone must enter the same code.</p><input id="eng-room" maxlength="32" value="'+String(p.room||'echoes-below').replace(/[^a-zA-Z0-9_-]/g,'')+'" aria-label="Room code" style="width:100%;padding:13px;background:#111820;color:#fff;border:1px solid #756b59;margin:8px 0;font:16px system-ui">':'')+'<p>Desktop: WASD + mouse. Phone: touch pad + drag to look.</p><button>ENTER THE STATION</button><p class="net-status" style="font:12px system-ui;color:#b9a477"></p></div>';wrap.append(overlay);
 const scare=document.createElement('div');scare.className='scare';scare.setAttribute('aria-hidden','true');scare.innerHTML='<svg viewBox="0 0 500 500" role="presentation"><path fill="#050303" d="M250 20C115 20 55 130 72 275c10 90 72 190 178 205 106-15 168-115 178-205C445 130 385 20 250 20Z"/><path fill="#f3eeee" d="M115 190Q180 115 220 205Q165 250 115 190ZM385 190Q320 115 280 205Q335 250 385 190Z"/><path fill="#c40000" d="M135 185Q180 160 207 204L155 214ZM365 185Q320 160 293 204L345 214Z"/><path fill="#d9d0c8" d="M165 315Q250 265 335 315L320 420Q250 455 180 420Z"/><path fill="#080606" d="M185 330L205 400L225 330L245 405L265 330L285 400L305 330L320 415Q250 445 180 415Z"/></svg>';wrap.append(scare);
 overlay.querySelector('button').addEventListener('click',()=>{if(p.multiplayer){const roomCode=(overlay.querySelector('#eng-room')?.value||'').trim();if(roomCode.length<3){overlay.querySelector('.net-status').textContent='Room code must be at least 3 characters.';return}try{networkRoom=joinRoom({appId:'engcode-echoes-below-v1'},roomCode);const [sendState,onState]=networkRoom.makeAction('player-state');sendNetworkState=sendState;onState((data,peerId)=>{if(!data||!Number.isFinite(data.x)||!Number.isFinite(data.z))return;let item=remotePlayers.get(peerId);if(!item){const mesh=new THREE.Mesh(new THREE.CapsuleGeometry(.32,1,3,6),new THREE.MeshStandardMaterial({color:0x79d9d1,emissive:0x164c49,emissiveIntensity:1.2}));scene.add(mesh);item={mesh,data};remotePlayers.set(peerId,item)}item.data=data;item.mesh.position.set(data.x,1.05,data.z);item.mesh.rotation.y=Number(data.yaw)||0;if(Array.isArray(data.taken)){for(let i=0;i<Math.min(shards.length,data.taken.length);i++){if(data.taken[i]&&!shards[i].taken){shards[i].taken=true;scene.remove(shards[i].group)}}collected=shards.filter(s=>s.taken).length;hud.querySelector('.count').textContent='POWER CELLS '+collected+' / '+shards.length}});networkRoom.onPeerLeave(peerId=>{const item=remotePlayers.get(peerId);if(item){scene.remove(item.mesh);remotePlayers.delete(peerId)}});overlay.querySelector('.net-status').textContent='Connecting to room '+roomCode+'…'}catch(error){overlay.querySelector('.net-status').textContent='Could not create multiplayer room: '+String(error.message||error);return}}started=true;overlay.remove();if(renderer.domElement.requestPointerLock&&matchMedia('(pointer:fine)').matches)renderer.domElement.requestPointerLock()});
 const pad=document.createElement('div');pad.className='touch';pad.innerHTML='<button data-k="w">▲</button><button data-k="a">◀</button><button data-k="s">▼</button><button data-k="d">▶</button>';wrap.append(pad);
 pad.querySelectorAll('button').forEach(b=>{const k=b.dataset.k;b.addEventListener('pointerdown',e=>{e.preventDefault();touchKeys[k]=true});['pointerup','pointerleave','pointercancel'].forEach(ev=>b.addEventListener(ev,()=>touchKeys[k]=false))});
 addEventListener('keydown',e=>{keys[e.key.toLowerCase()]=true;if(['ArrowUp','ArrowDown','ArrowLeft','ArrowRight',' '].includes(e.key))e.preventDefault()});
 addEventListener('keyup',e=>keys[e.key.toLowerCase()]=false);
 let dragging=false,px=0,py=0;renderer.domElement.addEventListener('pointerdown',e=>{if(e.pointerType==='touch'){dragging=true;px=e.clientX;py=e.clientY}});addEventListener('pointerup',()=>dragging=false);renderer.domElement.addEventListener('pointermove',e=>{if(document.pointerLockElement===renderer.domElement){yaw-=e.movementX*.0022;pitch-=e.movementY*.0018}else if(dragging){yaw-=(e.clientX-px)*.004;pitch-=(e.clientY-py)*.003;px=e.clientX;py=e.clientY}});
 document.addEventListener('mousemove',e=>{if(document.pointerLockElement===renderer.domElement){yaw-=e.movementX*.0022;pitch-=e.movementY*.0018}});
 function triggerScare(){if(scareBusy||ended)return;scareBusy=true;scare.classList.add('show');renderer.domElement.style.transform='translate(5px,-3px) scale(1.015)';try{const AC=window.AudioContext||window.webkitAudioContext;if(AC){const ac=new AC();const osc=ac.createOscillator(),gain=ac.createGain(),filter=ac.createBiquadFilter();osc.type='sawtooth';osc.frequency.setValueAtTime(190,ac.currentTime);osc.frequency.exponentialRampToValueAtTime(42,ac.currentTime+.72);filter.type='lowpass';filter.frequency.value=950;gain.gain.setValueAtTime(.0001,ac.currentTime);gain.gain.exponentialRampToValueAtTime(.24,ac.currentTime+.035);gain.gain.exponentialRampToValueAtTime(.0001,ac.currentTime+.9);osc.connect(filter);filter.connect(gain);gain.connect(ac.destination);osc.start();osc.stop(ac.currentTime+.92);osc.onended=()=>ac.close()}}catch(error){console.warn('Scare audio unavailable',error)}setTimeout(()=>{scare.classList.remove('show');renderer.domElement.style.transform='';scareBusy=false},1050)}
 function finishScreen(success){ended=true;won=success;document.exitPointerLock?.();overlay.innerHTML='<div class="panel"><div class="eyebrow">'+(success?'THE LIGHTS REMEMBER':'THE NIGHT CONTINUES')+'</div><h1>'+(success?'YOU FOUND THE WAY':'LOST IN THE FOG')+'</h1><p>'+(success?'The gate opens. The graveyard falls quiet.':'The fragments are still out there. Take a breath and try again.')+'</p><button>PLAY AGAIN</button></div>';wrap.append(overlay);overlay.querySelector('button').addEventListener('click',()=>location.reload())}
 function animate(now){requestAnimationFrame(animate);const dt=Math.min(.04,(now-(last||now))/1000);last=now;if(started&&!ended){elapsed+=dt;if(elapsed>=nextScareAt){triggerScare();nextScareAt=elapsed+22+Math.random()*24}const forward=(keys.w||keys.arrowup||touchKeys.w?1:0)-(keys.s||keys.arrowdown||touchKeys.s?1:0);const side=(keys.d||keys.arrowright||touchKeys.d?1:0)-(keys.a||keys.arrowleft||touchKeys.a?1:0);const dir=new THREE.Vector3(side,0,-forward);if(dir.lengthSq())dir.normalize().applyAxisAngle(new THREE.Vector3(0,1,0),yaw);camera.position.addScaledVector(dir,p.speed*dt);camera.position.y=1.7;camera.rotation.order='YXZ';camera.rotation.set(Math.max(-1.25,Math.min(1.25,pitch)),yaw,0);
 for(let i=0;i<shards.length;i++){const s=shards[i];if(s.taken)continue;s.group.rotation.y+=dt*.8;s.group.position.y+=Math.sin(elapsed*2+i)*.0015;if(camera.position.distanceTo(s.group.position)<1.25){s.taken=true;scene.remove(s.group);collected++;hud.querySelector('.count').textContent='POWER CELLS '+collected+' / '+shards.length;hud.querySelector('.hint').textContent='A FRAGMENT GLOWS IN YOUR HAND'}} 
 const ghostItem=loaded.find(x=>x.name.toLowerCase()==='ghost');if(ghostItem&&collected>0){ghost=ghostItem.model;const toPlayer=new THREE.Vector3(camera.position.x-ghost.position.x,0,camera.position.z-ghost.position.z);const d=toPlayer.length();if(d>4.5&&d<38){toPlayer.normalize();ghost.position.addScaledVector(toPlayer,dt*(.45+collected*.16));ghost.lookAt(camera.position.x,ghost.position.y,camera.position.z)}}
 if(sendNetworkState&&now-lastNetworkSend>100){sendNetworkState({x:camera.position.x,z:camera.position.z,yaw,collected,taken:shards.map(s=>s.taken)});lastNetworkSend=now}
 if(collected===shards.length&&camera.position.distanceTo(new THREE.Vector3(p.exit.x,1.5,p.exit.z))<3.2)finishScreen(true);
 hud.querySelector('.clock').textContent=collected===shards.length?'THE GATE IS OPEN':'LISTEN TO THE WIND';
 }
 for(const item of loaded)if(item.mixer)item.mixer.update(dt);
 renderer.render(scene,camera)}
 window.__lastLightStage='animation startup';
 requestAnimationFrame(animate);
 addEventListener('resize',()=>{camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight)});
 window.__lastLightStage='ready';
 return wrap;
}`
