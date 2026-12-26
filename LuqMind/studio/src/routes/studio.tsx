import {useEffect,useState} from "react"
import {Activity,MessageSquare,Plug,Send,ShieldCheck,Sparkles,WandSparkles,Code2} from "lucide-react"
import {Button} from "../components/ui/button"
import {Card,CardContent,CardHeader,CardTitle} from "../components/ui/card"
import {Textarea} from "../components/ui/textarea"

type ChatEvent={type:string,data:any}
export function StudioPage(){
 const [gateway,setGateway]=useState("")
 const [token,setToken]=useState(localStorage.getItem("luqmind_token")||"")
 const [prompt,setPrompt]=useState("")
 const [answer,setAnswer]=useState("")
 const [status,setStatus]=useState("Connecting…")
 const [streaming,setStreaming]=useState(false)
 const [tools,setTools]=useState<string[]>([])

 async function discover(){
  const saved=localStorage.getItem("luqmind_gateway")
  const candidates=[saved,window.location.origin,"http://127.0.0.1:8787"].filter(Boolean) as string[]
  for(const raw of [...new Set(candidates)]){
   const candidate=raw.replace(/\/$/,"")
   try{const response=await fetch(candidate+"/health",{signal:AbortSignal.timeout(2500)});if(response.ok){setGateway(candidate);localStorage.setItem("luqmind_gateway",candidate);setStatus("Connected");return}}catch{}
  }
  try{
   const response=await fetch("./gateway.json",{cache:"no-store"})
   if(response.ok){const config=await response.json();if(typeof config.url==="string"&&config.url.startsWith("https://")){const candidate=config.url.replace(/\/$/,"");const health=await fetch(candidate+"/health",{signal:AbortSignal.timeout(4000)});if(health.ok){setGateway(candidate);localStorage.setItem("luqmind_gateway",candidate);setStatus("Connected");return}}}
  }catch{}
  setStatus("Gateway offline")
 }
 async function ensureSession(){
  const saved=localStorage.getItem("luqmind_token")
  if(saved){setToken(saved);return saved}
  const username="guest"+crypto.randomUUID().replace(/-/g,"").slice(0,12)
  const password=crypto.randomUUID()+crypto.randomUUID()
  const response=await fetch(gateway+"/auth/register",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({username,password})})
  if(!response.ok)throw Error("Could not create your free LuqMind session ("+response.status+")")
  const data=await response.json()
  localStorage.setItem("luqmind_token",data.token)
  setToken(data.token)
  return data.token
 }
 useEffect(()=>{void discover()},[])
 async function send(){
  if(!gateway||!prompt.trim()||streaming)return
  setStreaming(true);setAnswer("");setTools([])
  try{
   const authToken=token||await ensureSession()
   const response=await fetch(gateway+"/v1/agent/runs",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+authToken},body:JSON.stringify({model:"luqmind-v1",messages:[{role:"user",content:prompt}],stream:true,max_tokens:512})})
   if(!response.ok||!response.body)throw Error("LuqMind request failed: "+response.status+" "+(await response.text()).slice(0,300))
   const reader=response.body.getReader(),decoder=new TextDecoder()
   let buffer=""
   while(true){
    const {value,done}=await reader.read();if(done)break
    buffer+=decoder.decode(value,{stream:true})
    const frames=buffer.split(/\r?\n\r?\n/);buffer=frames.pop()||""
    for(const frame of frames){
     let eventName="message"
     for(const line of frame.split(/\r?\n/)){
      if(line.startsWith("event:"))eventName=line.slice(6).trim()
      if(!line.startsWith("data:"))continue
      const raw=line.slice(5).trim();if(!raw||raw==="[DONE]")continue
      try{
       const data=JSON.parse(raw)
       if(eventName==="assistant.delta")setAnswer(current=>current+(data.content||""))
       if(eventName==="tool.started")setTools(current=>[...current,"Using "+data.name])
       if(eventName==="tool.completed")setTools(current=>[...current,"Finished "+data.name])
       if(eventName==="tool.failed")setTools(current=>[...current,"Tool failed: "+data.name])
       if(data.choices?.[0]?.delta?.content)setAnswer(current=>current+data.choices[0].delta.content)
      }catch{}
     }
    }
   }
  }catch(error){setAnswer(error instanceof Error?error.message:String(error))}
  finally{setStreaming(false)}
 }
 return <div className="studio-shell">
  <aside className="sidebar">
   <div className="brand"><div className="brand-mark"><Sparkles size={18}/></div><div><strong>LuqMind</strong><span>AI WORKSPACE</span></div></div>
   <div className="workspace-label">WORKSPACE</div>
   <nav><button className="nav-item active"><MessageSquare size={17}/>Chat</button><button className="nav-item" onClick={()=>window.open(gateway+"/v1/plugins","_blank")}><Plug size={17}/>Connected tools</button><button className="nav-item" onClick={()=>window.open("https://github.com/luqmaan1007-collab/LuqBr/tree/feat/luqmind-v1-runtime/LuqMind/docs","_blank")}><Code2 size={17}/>REST API docs</button></nav>
   <div className="sidebar-bottom"><span className={status==="Connected"?"status-dot":"status-dot offline"}/>{status}</div>
  </aside>
  <main className="main-panel">
   <header className="topbar"><div><span className="eyebrow">YOUR AI AGENT</span><h1>Tell LuqMind what to do.</h1></div><div className="top-actions"><span className="connection-label"><span className={status==="Connected"?"status-dot":"status-dot offline"}/>{status}</span><Button variant="outline" size="sm" onClick={discover}><Activity size={15}/> Refresh</Button></div></header>
   <div className="content-grid">
    <section className="chat-column">
     <div className="welcome"><div className="welcome-icon"><WandSparkles size={22}/></div><h2>One chat. Every connected capability.</h2><p>Ask naturally. LuqMind decides whether to write code, create 3D assets, generate sound, or use a connected plugin.</p></div>
     <Card className="composer-card"><CardContent className="composer-content"><Textarea value={prompt} onChange={event=>setPrompt(event.target.value)} onKeyDown={event=>{if(event.key==="Enter"&&!event.shiftKey){event.preventDefault();void send()}}} placeholder="Build a game, create a 3D model, make sound, or use a connected tool…"/><div className="composer-footer"><span><Sparkles size={14}/> Agent mode · tools selected automatically</span><Button onClick={send} disabled={streaming||!prompt.trim()||!gateway}>{streaming?"Working…":"Send"}<Send size={15}/></Button></div></CardContent></Card>
     {tools.length>0&&<Card className="answer-card"><CardHeader><CardTitle><Activity size={16}/> Agent activity</CardTitle></CardHeader><CardContent><div className="answer-text">{tools.map((item,index)=><div key={index}>{item}</div>)}</div></CardContent></Card>}
     {answer&&<Card className="answer-card"><CardHeader><CardTitle><Sparkles size={16}/> LuqMind</CardTitle></CardHeader><CardContent><div className="answer-text">{answer}{streaming?<span className="cursor">▋</span>:null}</div></CardContent></Card>}
    </section>
    <aside className="right-column">
     <Card><CardHeader><CardTitle>Ready to use</CardTitle></CardHeader><CardContent><div className="status-row"><span className={status==="Connected"?"status-dot":"status-dot offline"}/>{status}</div><p className="microcopy">No API key needed for chat. LuqMind creates a free private browser session automatically. API keys are only for external apps and game integrations.</p><Button variant="secondary" className="w-full" onClick={discover}>Reconnect</Button></CardContent></Card>
     <Card><CardHeader><CardTitle>How tools work</CardTitle></CardHeader><CardContent className="stats"><div><span>3D & sound</span><strong>Ask in chat</strong></div><div><span>Roblox</span><strong>Only when bridged</strong></div><div><span>Agent</span><strong>Chooses tools</strong></div><div><span>REST API</span><strong>For your apps</strong></div></CardContent></Card>
    </aside>
   </div>
   <footer className="footer"><span><ShieldCheck size={14}/> Session token stays in this browser.</span><span><Activity size={14}/> LuqMind · Agent workspace</span></footer>
  </main>
 </div>
}
