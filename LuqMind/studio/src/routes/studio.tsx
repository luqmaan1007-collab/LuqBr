import {useEffect,useState} from "react"
import {Activity,Box,Braces,FileUp,Folder,MessageSquare,Plug,Send,Settings2,ShieldCheck,Sparkles,WandSparkles,Video,UserRound,Workflow} from "lucide-react"
import {Button} from "../components/ui/button"
import {Card,CardContent,CardHeader,CardTitle} from "../components/ui/card"
import {Input} from "../components/ui/input"
import {Textarea} from "../components/ui/textarea"

const sections=[
 {id:"chat",label:"Chat",icon:MessageSquare},
 {id:"studio",label:"3D & Roblox",icon:Box},
 {id:"media",label:"AI Media",icon:Video},
 {id:"agent",label:"Agent",icon:Workflow},
 {id:"files",label:"Files & HTML",icon:Folder},
 {id:"plugins",label:"Plugins & MCP",icon:Plug},
 {id:"api",label:"API Manager",icon:Settings2},
 {id:"account",label:"Account",icon:UserRound}
] as const
type Section=typeof sections[number]["id"]

export function StudioPage(){
 const [gateway,setGateway]=useState("")
 const [key,setKey]=useState(localStorage.getItem("luqmind_key")||"")
 const [prompt,setPrompt]=useState("")
 const [answer,setAnswer]=useState("")
 const [status,setStatus]=useState("Discovering gateway…")
 const [streaming,setStreaming]=useState(false)
 const [section,setSection]=useState<Section>("chat")
 const [legacyReload,setLegacyReload]=useState(0)

 async function discover(){
  const saved=localStorage.getItem("luqmind_gateway")
  const candidates=[saved,window.location.origin,"http://127.0.0.1:8787"].filter(Boolean) as string[]
  for(const raw of [...new Set(candidates)]){
   const candidate=raw.replace(/\/$/,"")
   try{
    const response=await fetch(candidate+"/health",{signal:AbortSignal.timeout(2200)})
    if(response.ok){setGateway(candidate);localStorage.setItem("luqmind_gateway",candidate);setStatus("Gateway online");return}
   }catch{}
  }
  try{
   const response=await fetch("./gateway.json",{cache:"no-store"})
   if(response.ok){
    const config=await response.json()
    if(typeof config.url==="string"&&config.url.startsWith("https://")){
     const candidate=config.url.replace(/\/$/,"")
     const health=await fetch(candidate+"/health",{signal:AbortSignal.timeout(4000)})
     if(health.ok){setGateway(candidate);localStorage.setItem("luqmind_gateway",candidate);setStatus("Gateway online");return}
    }
   }
  }catch{}
  setStatus("Gateway not found. Add gateway.json to this deployment or start the local gateway.")
 }
 useEffect(()=>{void discover()},[])

 async function send(){
  if(!gateway||!key||!prompt.trim()||streaming)return
  setStreaming(true);setAnswer("")
  try{
   const authToken=localStorage.getItem("luqmind_token")||key
   const response=await fetch(gateway+"/v1/chat/completions",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+authToken},body:JSON.stringify({model:"luqmind-v1",messages:[{role:"user",content:prompt}],stream:true,max_tokens:512})})
   if(!response.ok||!response.body)throw Error("Gateway request failed: "+response.status)
   const reader=response.body.getReader(),decoder=new TextDecoder()
   let buffer=""
   while(true){
    const {value,done}=await reader.read()
    if(done)break
    buffer+=decoder.decode(value,{stream:true})
    const frames=buffer.split(/\r?\n\r?\n/)
    buffer=frames.pop()||""
    for(const frame of frames){
     for(const line of frame.split(/\r?\n/)){
      if(!line.startsWith("data:"))continue
      const raw=line.slice(5).trim()
      if(!raw||raw==="[DONE]")continue
      try{
       const event=JSON.parse(raw)
       const delta=event.choices?.[0]?.delta?.content
       if(delta)setAnswer(current=>current+delta)
      }catch{}
     }
    }
   }
  }catch(error){setAnswer(error instanceof Error?error.message:String(error))}
  finally{setStreaming(false)}
 }
 const legacyUrl=gateway?"legacy/index.html?gateway="+encodeURIComponent(gateway)+"&page="+section+"&v="+legacyReload:"legacy/index.html?page="+section+"&v="+legacyReload
 function openSection(next:Section){setSection(next);if(next!=="chat")setLegacyReload(value=>value+1)}
 return <div className="studio-shell">
  <aside className="sidebar">
   <div className="brand"><div className="brand-mark"><Sparkles size={18}/></div><div><strong>LuqBot</strong><span>STUDIO</span></div></div>
   <div className="workspace-label">WORKSPACE</div>
   <nav>{sections.map(({id,label,icon:Icon})=><button key={id} onClick={()=>openSection(id)} className={section===id?"nav-item active":"nav-item"}><Icon size={17}/>{label}</button>)}</nav>
   <div className="sidebar-bottom"><span className={status==="Gateway online"?"status-dot":"status-dot offline"}/>{status}</div>
  </aside>
  <main className="main-panel">
   <header className="topbar"><div><span className="eyebrow">PERSONAL AI WORKSPACE</span><h1>{section==="chat"?"Build something extraordinary.":sections.find(item=>item.id===section)?.label}</h1></div><div className="top-actions"><span className="connection-label"><span className={status==="Gateway online"?"status-dot":"status-dot offline"}/>{status}</span><Button variant="outline" size="sm" onClick={discover}><Activity size={15}/> Refresh</Button></div></header>
   {section==="chat"?<div className="content-grid">
    <section className="chat-column">
     <div className="welcome"><div className="welcome-icon"><WandSparkles size={22}/></div><h2>What are we creating today?</h2><p>Build apps, design worlds, generate assets and ship projects with LuqBot.</p></div>
     <Card className="composer-card"><CardContent className="composer-content"><Textarea value={prompt} onChange={event=>setPrompt(event.target.value)} onKeyDown={event=>{if(event.key==="Enter"&&!event.shiftKey){event.preventDefault();void send()}}} placeholder="Describe what you want LuqBot to build…"/><div className="composer-footer"><span><Sparkles size={14}/> LuqBot · live streamed output</span><Button onClick={send} disabled={streaming||!prompt.trim()||!(key||localStorage.getItem("luqmind_token"))||!gateway}>{streaming?"Generating…":"Send"}<Send size={15}/></Button></div></CardContent></Card>
     {answer&&<Card className="answer-card"><CardHeader><CardTitle><Sparkles size={16}/> LuqBot</CardTitle></CardHeader><CardContent><div className="answer-text">{answer}{streaming?<span className="cursor">▋</span>:null}</div></CardContent></Card>}
    </section>
    <aside className="right-column">
     <Card><CardHeader><CardTitle>Connection</CardTitle></CardHeader><CardContent><div className="status-row"><span className={status==="Gateway online"?"status-dot":"status-dot offline"}/>{status}</div><Input value={key} onChange={event=>{setKey(event.target.value);localStorage.setItem("luqmind_key",event.target.value)}} type="password" placeholder="API key"/><p className="microcopy">Gateway URL is discovered automatically from saved settings, gateway.json or the same-origin API.</p><Button variant="secondary" className="w-full" onClick={discover}>Discover gateway</Button></CardContent></Card>
     <Card><CardHeader><CardTitle>Quick tools</CardTitle></CardHeader><CardContent className="quick-tools"><button onClick={()=>openSection("studio")}><Box size={17}/>3D & Roblox</button><button onClick={()=>openSection("agent")}><Braces size={17}/>Agent tools</button><button onClick={()=>openSection("plugins")}><Plug size={17}/>MCP plugins</button><button onClick={()=>openSection("files")}><FileUp size={17}/>Files & HTML</button></CardContent></Card>
     <Card><CardHeader><CardTitle>Runtime</CardTitle></CardHeader><CardContent className="stats"><div><span>Model</span><strong>LuqBot</strong></div><div><span>Responses</span><strong>Token streaming</strong></div><div><span>3D pipeline</span><strong>OBJ / PBR training</strong></div></CardContent></Card>
    </aside>
   </div>:<section className="integrated-tools"><div className="tools-toolbar"><div><strong>{sections.find(item=>item.id===section)?.label}</strong><p>Full LuqBot tool workspace · connected to the discovered gateway</p></div><Button size="sm" variant="outline" onClick={()=>setLegacyReload(value=>value+1)}>Reload tools</Button></div><iframe key={legacyUrl} title={"LuqBot "+section+" workspace"} src={legacyUrl} allow="clipboard-read; clipboard-write" /></section>}
   <footer className="footer"><span><ShieldCheck size={14}/> API credentials stay in this browser.</span><span><Activity size={14}/> LuqBot Studio</span></footer>
  </main>
 </div>
}
