import {useEffect,useRef,useState} from "react"
import {Activity,ArrowUp,Check,ChevronDown,Code2,Download,FileCode2,Globe,Headphones,KeyRound,LogOut,Menu,Paperclip,Plus,Plug,Settings2,Sparkles,Square,Mic,Volume2,VolumeX, X} from "lucide-react"


type Artifact={name:string,url?:string,kind:string,html?:string,audio?:string,image?:string}
type Message={id:string,role:"user"|"assistant",content:string,artifacts?:Artifact[],question?:boolean}
type Plugin={id:string,name:string,description:string,connected:boolean,download?:string}
type Conversation={id:string,title:string,created_at:number,updated_at:number}
const OFFLINE_MODE=import.meta.env.VITE_LUQMIND_OFFLINE==="1"

const makeId=()=>crypto.randomUUID()
const initial:Message={id:"welcome",role:"assistant",content:"Hey! I'm LuqMind. What would you like to make or figure out?"}
const storedUser=()=>{try{return JSON.parse(localStorage.getItem("luqmind_user")||"null")}catch{return null}}
const normalizeGatewayUrl=(value:string)=>value.trim().replace(/\/+$/,"").replace(/\/health$/i,"")

function findArtifacts(value:any,gateway:string):Artifact[]{
 const found:Artifact[]=[]
 const visit=(item:any)=>{
  if(!item||typeof item!=="object")return
  const url=typeof item.download==="string"?item.download:typeof item.url==="string"&&item.url.startsWith("/v1/files/")?item.url:""
  if(url){
   const name=String(item.filename||item.name||item.path||"Generated file")
   const kind=name.toLowerCase().endsWith(".html")?"html":name.toLowerCase().endsWith(".png")||name.toLowerCase().endsWith(".jpg")||name.toLowerCase().endsWith(".jpeg")?"image":name.toLowerCase().endsWith(".zip")||url.includes("/v1/files/")?"archive":"file"
   found.push({name,url:url.startsWith("http")?url:gateway+url,kind,html:typeof item.preview_html==="string"?item.preview_html:typeof item.html==="string"?item.html:undefined,image:typeof item.preview_data_url==="string"?item.preview_data_url:undefined})
  }
  const html=typeof item.preview_html==="string"?item.preview_html:typeof item.html==="string"?item.html:""
  if(html&&!url)found.push({name:String(item.path||item.filename||"Preview.html"),kind:"html",html})
  if(typeof item.audio_base64==="string")found.push({name:String(item.filename||"Generated sound.wav"),kind:"audio",audio:"data:"+(item.mime_type||"audio/wav")+";base64,"+item.audio_base64})
  if(Array.isArray(item))item.forEach(visit)
  else Object.values(item).forEach(visit)
 }
 visit(value)
 return found.filter((item,index)=>found.findIndex(other=>other.url===item.url&&other.name===item.name)===index).slice(0,8)
}

export function StudioPage(){
 const [gateway,setGateway]=useState(()=>OFFLINE_MODE?"http://127.0.0.1:8787":"")
 const [gatewayDraft,setGatewayDraft]=useState(()=>localStorage.getItem("luqmind_gateway")||"")
 const [chatReady,setChatReady]=useState(false)
 const [token,setToken]=useState(()=>OFFLINE_MODE?"luqmind-offline-local":localStorage.getItem("luqmind_token")||"")
 const [authUser,setAuthUser]=useState<{id:string,username:string}|null>(()=>OFFLINE_MODE?{id:"offline-local",username:"Local user"}:storedUser())
 const [authChecking,setAuthChecking]=useState(()=>!OFFLINE_MODE&&Boolean(localStorage.getItem("luqmind_token")) )
 const [authMode,setAuthMode]=useState<"login"|"register">("login")
 const [authUsername,setAuthUsername]=useState("")
 const [authPassword,setAuthPassword]=useState("")
 const [authError,setAuthError]=useState("")
 const [authBusy,setAuthBusy]=useState(false)
 const [apiOpen,setApiOpen]=useState(false)
 const [apiKeys,setApiKeys]=useState<any[]>([])
 const [availableModels,setAvailableModels]=useState<string[]>(["luqmind-v1"])
 const [keyName,setKeyName]=useState("My app")
 const [selectedModel,setSelectedModel]=useState("luqmind-v1")
 const [newApiKey,setNewApiKey]=useState("")
 const [keyBusy,setKeyBusy]=useState(false)
 const [selectedFiles,setSelectedFiles]=useState<File[]>([])
 const [localModels,setLocalModels]=useState<any[]>([])
 const [modelUploadBusy,setModelUploadBusy]=useState("")
 const [status,setStatus]=useState("Connecting")
 const [messages,setMessages]=useState<Message[]>([initial])
 const [conversationId,setConversationId]=useState<string>(()=>makeId())
 const [chatHistory,setChatHistory]=useState<Conversation[]>([])
 const [historyLoading,setHistoryLoading]=useState(false)
 const [prompt,setPrompt]=useState("")
 const [busy,setBusy]=useState(false)
 const [activity,setActivity]=useState<string[]>([])
 const [voiceEnabled,setVoiceEnabled]=useState(false)
 const [voiceNotice,setVoiceNotice]=useState("")
 const [voiceGender,setVoiceGender]=useState<"female"|"male">(()=>localStorage.getItem("luqmind_voice_gender")==="male"?"male":"female")
 const [voiceTone,setVoiceTone]=useState(()=>Number(localStorage.getItem("luqmind_voice_tone")||"1"))
 const [availableVoices,setAvailableVoices]=useState<SpeechSynthesisVoice[]>([])
 const [selectedVoiceURI,setSelectedVoiceURI]=useState(()=>localStorage.getItem("luqmind_voice_uri")||"")
 const [voiceRate,setVoiceRate]=useState(()=>Number(localStorage.getItem("luqmind_voice_rate")||"1"))
 const [voiceListening,setVoiceListening]=useState(false)
 const [activePage,setActivePage]=useState<"chat"|"voice">("chat")
 const voiceReplyRef=useRef(false)
 const recognitionRef=useRef<any>(null)
 const [plugins,setPlugins]=useState<Plugin[]>([])
 const [pluginId,setPluginId]=useState("roblox-studio-bridge")
 const [pluginUrl,setPluginUrl]=useState("")
 const [pluginToken,setPluginToken]=useState("")
 const [pluginMessage,setPluginMessage]=useState("")
 const [pluginsOpen,setPluginsOpen]=useState(false)
 const [settingsOpen,setSettingsOpen]=useState(false)
 const [preview,setPreview]=useState<Artifact|null>(null)
 const [mobileMenu,setMobileMenu]=useState(false)
 const endRef=useRef<HTMLDivElement>(null)
 const inputRef=useRef<HTMLTextAreaElement>(null)
 const fileInputRef=useRef<HTMLInputElement>(null)

 async function discover(){
  const candidates=(OFFLINE_MODE?["http://127.0.0.1:8787"]: [localStorage.getItem("luqmind_gateway"),window.location.origin,"http://127.0.0.1:8787"]).filter(Boolean) as string[]
  for(const raw of [...new Set(candidates)]){
   const candidate=normalizeGatewayUrl(raw)
   try{const response=await fetch(candidate+"/health",{signal:AbortSignal.timeout(2500)});if(response.ok){const health=await response.json();setGateway(candidate);setGatewayDraft(candidate);setChatReady(Boolean(health.chat_ready));localStorage.setItem("luqmind_gateway",candidate);setStatus(health.chat_ready?"Ready":"Local model unavailable");return}}catch{}
  }
  try{const response=await fetch("./gateway.json",{cache:"no-store"});if(response.ok){const data=await response.json();if(typeof data.url==="string"){const candidate=normalizeGatewayUrl(data.url);const health=await fetch(candidate+"/health",{signal:AbortSignal.timeout(4000)});if(health.ok){const info=await health.json();setGateway(candidate);setGatewayDraft(candidate);setChatReady(Boolean(info.chat_ready));localStorage.setItem("luqmind_gateway",candidate);setStatus(info.chat_ready?"Ready":"Local model unavailable");return}}}}catch{}
  setStatus("Gateway offline")
  setAuthChecking(false)
 }
 async function ensureSession(){
  if(!token||!authUser)throw Error("Sign in to your LuqMind account first.")
  if(!gateway)throw Error("The LuqMind API gateway is offline.")
  return token
 }
 async function saveGateway(){
  const candidate=normalizeGatewayUrl(gatewayDraft)
  if(!candidate){setAuthError("Enter the LuqMind API URL.");return}
  if(!/^https?:\/\//i.test(candidate)){setAuthError("Enter a full API URL beginning with https:// or http://.");return}
  try{
   const response=await fetch(candidate+"/health",{signal:AbortSignal.timeout(8000)})
   if(!response.ok)throw Error("The URL responded, but /health returned HTTP "+response.status+". Check that you copied the public LuqMind API URL.")
   const data=await response.json()
   if(data.service!=="luqmind-api")throw Error("This URL is reachable, but it is not a LuqMind API gateway.")
   localStorage.setItem("luqmind_gateway",candidate)
   setGateway(candidate)
   setGatewayDraft(candidate)
   setChatReady(Boolean(data.chat_ready))
   setStatus(data.chat_ready?"Ready":"Local model unavailable")
   setAuthError(data.chat_ready?"API connected and model ready.":"API connected successfully. The model checkpoint is not loaded on the server yet; the URL is valid.")
  }catch(error){setAuthError(error instanceof Error?error.message:String(error))}
 }
 async function authenticate(){
  if(!gateway){setAuthError("The LuqMind API gateway is offline.");return}
  setAuthBusy(true);setAuthError("")
  try{
   const response=await fetch(gateway+(authMode==="register"?"/auth/register":"/auth/login"),{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({username:authUsername,password:authPassword})})
   const data=await response.json()
   if(!response.ok)throw Error(data.error?.message||"Authentication failed")
   localStorage.setItem("luqmind_token",data.token);localStorage.setItem("luqmind_user",JSON.stringify(data.user));setToken(data.token);setAuthUser(data.user);setStatus(current=>current==="Local model unavailable"?current:"Ready")
  }catch(error){setAuthError(error instanceof Error?error.message:String(error))}
  finally{setAuthBusy(false)}
 }
 async function loadModels(auth=token){
  if(!gateway||!auth)return
  const response=await fetch(gateway+"/v1/models",{headers:{Authorization:"Bearer "+auth}})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not load models")
  const ids=(data.data||[]).map((item:any)=>item.id).filter((id:any)=>typeof id==="string")
  if(ids.length){setAvailableModels(ids);setSelectedModel(current=>ids.includes(current)?current:ids[0])}
 }
 async function loadLocalModels(){
  if(!gateway||!token)return
  const response=await fetch(gateway+"/v1/local-models",{headers:{Authorization:"Bearer "+token}})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not load local models")
  setLocalModels(data.data||[])
 }
 async function uploadLocalModel(file:File,kind:"ai"|"3d"|"audio"){
  if(!gateway||!token)throw Error("Sign in and connect the API gateway first")
  if(!file.name.toLowerCase().endsWith(".onnx"))throw Error("Choose an ONNX .onnx file")
  setModelUploadBusy(kind)
  try{
   const response=await fetch(gateway+"/v1/local-models/upload?kind="+kind+"&filename="+encodeURIComponent(file.name),{method:"POST",headers:{Authorization:"Bearer "+token,"Content-Type":"application/octet-stream"},body:file})
   const data=await response.json()
   if(!response.ok)throw Error(data.error?.message||"Model upload failed")
   await loadLocalModels()
   setAuthError(data.message||"Model stored")
  }finally{setModelUploadBusy("")}
 }
 async function deleteLocalModel(kind:string,filename:string){
  const response=await fetch(gateway+"/v1/local-models/"+kind+"/"+encodeURIComponent(filename),{method:"DELETE",headers:{Authorization:"Bearer "+token}})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not delete model")
  await loadLocalModels()
 }
 async function loadApiKeys(){
  if(!gateway||!token)return
  const response=await fetch(gateway+"/v1/account/keys",{headers:{Authorization:"Bearer "+token}})
  const data=await response.json()
  if(!response.ok){if(response.status===404)throw Error("The connected gateway does not support account API keys yet. Redeploy the latest LuqBot gateway, then refresh.");throw Error(data.error?.message||"Could not load API keys (HTTP "+response.status+")")}
  setApiKeys(data.data||[])
 }
 async function createApiKey(){
  if(!gateway||!token)throw Error("Sign in and connect the API gateway first")
  setKeyBusy(true);setNewApiKey("")
  try{
   const response=await fetch(gateway+"/v1/account/keys",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+token},body:JSON.stringify({name:keyName,model:selectedModel})})
   const data=await response.json()
   if(!response.ok){if(response.status===404)throw Error("The connected gateway is outdated and does not have the account API key endpoint. Redeploy the latest LuqBot gateway.");throw Error(data.error?.message||"Could not create API key (HTTP "+response.status+")")}
   setNewApiKey(data.key);await loadApiKeys()
  }finally{setKeyBusy(false)}
 }
 async function revokeApiKey(id:string){
  const response=await fetch(gateway+"/v1/account/keys/"+encodeURIComponent(id),{method:"DELETE",headers:{Authorization:"Bearer "+token}})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not revoke API key")
  await loadApiKeys()
 }
 async function signOut(){
  localStorage.removeItem("luqmind_token");localStorage.removeItem("luqmind_user");setToken("");setAuthUser(null);setAuthChecking(false);setMessages([initial]);setConversationId(makeId());setApiOpen(false)
 }
 async function uploadAttachments(files:File[],auth=token){
  const context:string[]=[]
  for(const file of files){
   if(file.size>24*1024*1024)throw Error(file.name+" is larger than the 24 MB upload limit")
   const bytes=new Uint8Array(await file.arrayBuffer())
   let binary=""
   for(let offset=0;offset<bytes.length;offset+=0x8000)binary+=String.fromCharCode(...bytes.subarray(offset,offset+0x8000))
   const encoded=btoa(binary)
   const response=await fetch(gateway+"/v1/uploads",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({filename:file.name,mime_type:file.type||"application/octet-stream",data:encoded})})
   const data=await response.json()
   if(!response.ok)throw Error(data.error?.message||"Upload failed: "+file.name)
   if(file.type.startsWith("image/")){
    const vision=await fetch(gateway+"/v1/vision/analyze",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({image_base64:encoded,mime_type:file.type,prompt:"Describe this image accurately for the user's request."})})
    const result=await vision.json()
    context.push(vision.ok&&result.text?"Image "+file.name+": "+result.text:result.error?.message?"Image "+file.name+" OCR text: "+(data.ocr_text||"No readable text detected.")+". Pixel-level image understanding failed; only OCR text is available.":"Image "+file.name+" OCR text: "+(data.ocr_text||"No readable text detected.")+". Pixel-level image understanding failed; only OCR text is available.")
   }else if(data.text)context.push("File "+file.name+" contents:\n"+data.text)
   else context.push("File "+file.name+" uploaded successfully.")
  }
  return context.join("\n\n")
 }
 async function loadPlugins(auth=token){
  if(!gateway||!auth)return
  try{const response=await fetch(gateway+"/v1/plugins",{headers:{Authorization:"Bearer "+auth}});if(response.ok){const data=await response.json();setPlugins(data.plugins||[])}}catch{}
 }
 useEffect(()=>{void discover()},[])
 async function loadChatHistory(auth=token){
  if(!gateway||!auth)return
  setHistoryLoading(true)
  try{const response=await fetch(gateway+"/v1/conversations",{headers:{Authorization:"Bearer "+auth}})
   if(!response.ok)throw Error("Could not load chat history")
   const data=await response.json();setChatHistory(Array.isArray(data.data)?data.data:[])
  }catch(error){setStatus("Chat history unavailable");console.warn(error)}
  finally{setHistoryLoading(false)}
 }
 async function saveConversation(id:string,items:Message[]){
  const saved=items.filter(item=>item.id!=="welcome").map(item=>({role:item.role,content:item.content||""})).filter(item=>item.content.trim())
  if(!gateway||!token||!saved.length)return
  const response=await fetch(gateway+"/v1/conversations/save",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+token},body:JSON.stringify({id,messages:saved})})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not save chat")
  setChatHistory(current=>[data,...current.filter(item=>item.id!==id)].sort((a,b)=>b.updated_at-a.updated_at))
 }
 async function openConversation(id:string){
  if(!gateway||!token)return
  const response=await fetch(gateway+"/v1/conversations/"+encodeURIComponent(id),{headers:{Authorization:"Bearer "+token}})
  const data=await response.json()
  if(!response.ok)throw Error(data.error?.message||"Could not open chat")
  setConversationId(id);setMessages([initial,...(data.messages||[]).map((item:any,index:number)=>({id:id+"-"+index,role:item.role,content:item.content} as Message))]);setActivity([]);setMobileMenu(false)
 }
 async function deleteConversation(id:string){
  const response=await fetch(gateway+"/v1/conversations/"+encodeURIComponent(id),{method:"DELETE",headers:{Authorization:"Bearer "+token}})
  if(!response.ok)throw Error("Could not delete chat")
  setChatHistory(current=>current.filter(item=>item.id!==id))
  if(conversationId===id)newChat()
 }
 useEffect(()=>{if(OFFLINE_MODE){setAuthUser({id:"offline-local",username:"Local user"});setAuthChecking(false);return}if(!gateway||!token){if(!token)setAuthChecking(false);return}let active=true;setAuthChecking(true);void fetch(gateway+"/auth/me",{headers:{Authorization:"Bearer "+token}}).then(async response=>{if(response.status===401){localStorage.removeItem("luqmind_token");localStorage.removeItem("luqmind_user");if(active){setToken("");setAuthUser(null)}return}if(!response.ok)throw Error("Gateway temporarily unavailable (HTTP "+response.status+")");const data=await response.json();if(!active)return;localStorage.setItem("luqmind_user",JSON.stringify(data.user));setAuthUser(data.user);void loadModels(token).catch(()=>{});void loadChatHistory(token)}).catch(error=>{if(!active)return;setStatus("Gateway unavailable · retrying");if(!authUser){const cached=storedUser();if(cached)setAuthUser(cached)}console.warn(error)}).finally(()=>{if(active)setAuthChecking(false)});return()=>{active=false}},[gateway,token])
 useEffect(()=>{endRef.current?.scrollIntoView({behavior:"smooth"})},[messages,activity])
 useEffect(()=>{
  if(!("speechSynthesis" in window))return
  const refresh=()=>setAvailableVoices(window.speechSynthesis.getVoices())
  refresh()
  window.speechSynthesis.addEventListener?.("voiceschanged",refresh)
  window.speechSynthesis.onvoiceschanged=refresh
  return()=>{window.speechSynthesis.removeEventListener?.("voiceschanged",refresh);window.speechSynthesis.onvoiceschanged=null}
 },[])
 function speakMessage(value:string){
  const text=value.trim()
  if(!text)return
  if(!("speechSynthesis" in window)||!("SpeechSynthesisUtterance" in window)){setVoiceNotice("Speech output is not supported by this browser.");return}
  window.speechSynthesis.cancel()
  const utterance=new SpeechSynthesisUtterance(text.slice(0,12000))
  utterance.rate=Math.max(0.7,Math.min(1.3,voiceRate))
  utterance.pitch=Math.max(0.6,Math.min(1.5,voiceTone))
  const language=/[åäö]/i.test(text)?"sv-SE":"en-US"
  const voices=window.speechSynthesis.getVoices()
  const languageVoices=voices.filter(voice=>voice.lang.toLowerCase().startsWith(language.slice(0,2)))
  const malePattern=/\bmale\b|\bman\b|david|mark|daniel|james|alex|fred|thomas|oliver|aaron|guy|lee|jorge/i
  const femalePattern=/\bfemale\b|\bwoman\b|zira|samantha|victoria|karen|susan|ava|sara/i
  const genderVoice=languageVoices.find(voice=>voice.name.match(voiceGender==="female"?femalePattern:malePattern))
  const selectedVoice=voices.find(voice=>voice.voiceURI===selectedVoiceURI)
  utterance.lang=language
  utterance.voice=selectedVoice||genderVoice||languageVoices[0]||voices.find(voice=>voice.lang.toLowerCase().startsWith("en"))||null
  if(!selectedVoice&&!genderVoice&&voiceGender==="male")utterance.pitch=Math.min(utterance.pitch,0.72)
  utterance.onerror=()=>setVoiceNotice("Could not play speech. Check your device voices.")
  utterance.onend=()=>setVoiceNotice("")
  window.speechSynthesis.speak(utterance)
  setVoiceNotice("LuqMind is speaking")
 }
 function startVoiceChat(){
  const speechWindow=window as any
  const Recognition=speechWindow.SpeechRecognition||speechWindow.webkitSpeechRecognition
  if(!Recognition){setVoiceNotice("Voice input is not supported in this browser. Try Chrome.");return}
  if(recognitionRef.current){recognitionRef.current.stop();recognitionRef.current=null}
  const recognition=new Recognition()
  recognition.lang=navigator.language||"sv-SE"
  recognition.continuous=false
  recognition.interimResults=false
  recognition.maxAlternatives=1
  recognition.onstart=()=>{setVoiceListening(true);voiceReplyRef.current=true;setVoiceEnabled(true);setVoiceNotice("Listening… speak now")}
  recognition.onresult=(event:any)=>{
   const transcript=String(event.results?.[0]?.[0]?.transcript||"").trim()
   if(transcript){setPrompt(transcript);setVoiceNotice("You: "+transcript);void send(transcript)}
  }
  recognition.onerror=(event:any)=>setVoiceNotice(event.error==="not-allowed"?"Microphone permission was denied. Allow microphone access in your browser.":"Voice input error: "+event.error)
  recognition.onend=()=>{setVoiceListening(false);recognitionRef.current=null}
  recognitionRef.current=recognition
  try{recognition.start()}catch(error){setVoiceListening(false);setVoiceNotice(error instanceof Error?error.message:"Could not start microphone")}
 }
 async function send(overrideText?:string){
  const text=(overrideText??prompt).trim()
  if((!text&&!selectedFiles.length)||busy||!gateway||!token||!authUser)return
  if(!chatReady){
   if(selectedFiles.length){
    const files=[...selectedFiles]
    setPrompt("");setSelectedFiles([]);setBusy(true)
    const user:Message={id:makeId(),role:"user",content:text||"Upload these files"}
    const assistant:Message={id:makeId(),role:"assistant",content:""}
    setMessages(current=>[...current,user,assistant])
    try{
     const auth=await ensureSession()
     const uploadedContext=await uploadAttachments(files,auth)
     const notice="Uploaded "+files.length+" file(s) successfully. "+(uploadedContext?"Extracted content is available below.\n\n"+uploadedContext.slice(0,6000):"The files are stored on the LuqMind server.")
     setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:notice}:item))
     try{await saveConversation(conversationId,[...messages,user,{...assistant,content:notice}])}catch{}
    }catch(error){
     setSelectedFiles(current=>[...files,...current])
     setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:error instanceof Error?error.message:String(error)}:item))
    }finally{setBusy(false);inputRef.current?.focus()}
    return
   }
   const user:Message={id:makeId(),role:"user",content:text}
   const notice:Message={id:makeId(),role:"assistant",content:"Your API URL is connected, but the LuqMind checkpoint is not loaded. You can still upload files; chat and analysis will be available when the LuqMind model starts."}
   setMessages(current=>[...current,user,notice])
   setPrompt("")
   return
  }
  setPrompt("");setBusy(true);setActivity([])
  const filesToUpload=[...selectedFiles];setSelectedFiles([])
  let uploadsCompleted=filesToUpload.length===0
  const user:Message={id:makeId(),role:"user",content:text}
  const assistant:Message={id:makeId(),role:"assistant",content:"",artifacts:[]}
  const next=[...messages,user,assistant]
  setMessages(next)
  let assistantText=""
  try{
   const auth=await ensureSession()
   const uploadedContext=filesToUpload.length?await uploadAttachments(filesToUpload,auth):""
   uploadsCompleted=true
   const csvFile=filesToUpload.find(file=>file.name.toLowerCase().endsWith(".csv"))
   if(csvFile&&/(analy[sz]|dataset|spreadsheet|csv|statistics|statistik|chart|diagram|data)/i.test(text)){
    const csvText=await csvFile.text()
    const analysisResponse=await fetch(gateway+"/v1/data/analyze",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({csv_text:csvText})})
    const analysis=await analysisResponse.json()
    if(!analysisResponse.ok)throw Error(analysis.error?.message||"CSV analysis failed")
    const columns=(analysis.column_summary||[]).map((column:any)=>{
     if(column.type==="number")return column.column+": "+column.count+" values, mean "+Number(column.mean).toFixed(3)+", median "+Number(column.median).toFixed(3)+", min "+column.min+", max "+column.max+", missing "+column.missing
     return column.column+": "+column.count+" values, "+column.unique+" unique, missing "+column.missing+", common values "+(column.top_values||[]).map((item:any)=>item.value+" ("+item.count+")").join(", ")
    }).join("\n")
    const report="CSV analysis: "+csvFile.name+"\nRows: "+analysis.rows+" · Columns: "+analysis.columns+"\n\n"+columns+"\n\nSample rows:\n"+JSON.stringify(analysis.sample_rows,null,2)+"\n\nThis report was calculated by LuqMind local CSV analysis."
    setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:report}:item))
    try{await saveConversation(conversationId,[...next.slice(0,-1),{...assistant,content:report}])}catch{setActivity(["Chat response created, but saving chat history failed."])}
    return
   }
   const fullPrompt=[text,uploadedContext].filter(Boolean).join("\n\n")
   const conversation=next.filter(item=>item.id!=="welcome"||messages.length>1).map(item=>({role:item.role,content:item.id===user.id?fullPrompt:item.content})).filter(item=>item.content)
   const response=await fetch(gateway+"/v1/agent/runs",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({model:selectedModel,messages:[{role:"system",content:"You are LuqMind, a helpful assistant. Reply naturally and coherently in the same language as the user. If you cannot complete a request, say so plainly. Never output random fragments or pretend a tool succeeded."},...conversation],stream:true,max_tokens:512})})
   if(!response.ok||!response.body)throw Error("Request failed ("+response.status+"): "+(await response.text()).slice(0,300))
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
       if(eventName==="assistant.replace"){
        assistantText=String(data.content||"")
        setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:assistantText}:item))
       }
       if(eventName==="assistant.delta"||data.choices?.[0]?.delta?.content){
        const piece=data.content||data.choices?.[0]?.delta?.content||""
        assistantText+=piece
        setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:item.content+piece}:item))
       }
       if(eventName==="agent.stage"){
        const labels:Record<string,string>={responding:"LuqMind is writing…",thinking:"LuqMind is thinking through the request…",reviewing:"LuqMind is checking the answer…"}
        if(labels[data.stage])setActivity([labels[data.stage]])
       }
       if(eventName==="agent.review_passed")setActivity(["Finishing the answer…"])
       if(eventName==="agent.review_repaired")setActivity([])
       if(eventName==="agent.review_unavailable")setActivity(["Finishing the answer…"])
       if(eventName==="agent.question"){
        assistantText=String(data.question||"I need one detail before continuing.")
        setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:assistantText,question:true}:item))
        setActivity(current=>[...current,"Waiting for your answer · tap × to skip"])
       }
       if(eventName==="tool.started")setActivity(current=>[...current,"LuqMind is using "+String(data.name||"a tool")+(data.reason?" · "+String(data.reason):"")+"…"])
       if(eventName==="tool.completed"){
        const toolResult=data.result||{}
        setActivity(current=>[...current,"LuqMind finished "+String(data.name||"a step")+(toolResult.exit_code!==undefined?(toolResult.exit_code===0?" successfully.":" with an error.")+".":"." )])
        const artifacts=findArtifacts(data.result||{},gateway)
        if(artifacts.length)setMessages(current=>current.map(item=>item.id===assistant.id?{...item,artifacts:[...(item.artifacts||[]),...artifacts]}:item))
       }
       if(eventName==="tool.failed")setActivity(current=>[...current,"Could not use "+data.name+": "+(data.message||"tool error")])
       if(eventName==="agent.plan_failed"||eventName==="agent.plan_retry"||eventName==="agent.plan_recovered"||eventName==="agent.loop_reset"||eventName==="agent.review_started"||eventName==="agent.review_passed"||eventName==="agent.review_repaired"){}
      }catch{}
     }
    }
   }
   if(!assistantText)assistantText="I couldn't produce a response. The current model may not have followed the agent instruction format."
   setMessages(current=>current.map(item=>item.id===assistant.id&&!item.content?{...item,content:assistantText}:item))
   if(voiceEnabled||voiceReplyRef.current)speakMessage(assistantText)
   try{await saveConversation(conversationId,[...next.slice(0,-1),{...assistant,content:assistantText}])}catch{setActivity(current=>[...current,"Reply created, but chat history could not be saved."])}
  }catch(error){assistantText=error instanceof Error?error.message:String(error);if(!uploadsCompleted&&filesToUpload.length)setSelectedFiles(current=>[...filesToUpload,...current]);setMessages(current=>current.map(item=>item.id===assistant.id?{...item,content:assistantText}:item));try{await saveConversation(conversationId,[...next.slice(0,-1),{...assistant,content:assistantText}])}catch{}}
  finally{setBusy(false);inputRef.current?.focus()}
 }
 async function downloadArtifact(item:Artifact,forceDownload=false){
  if(item.html&&!forceDownload){setPreview(item);return}
  if(!item.url)return
  try{const response=await fetch(item.url,{headers:{Authorization:"Bearer "+token}});if(!response.ok)throw Error("Download failed")
   const blob=await response.blob(),url=URL.createObjectURL(blob),anchor=document.createElement("a")
   anchor.href=url;anchor.download=item.name;anchor.click();URL.revokeObjectURL(url)
  }catch{window.open(item.url,"_blank","noopener")}
 }
 async function connectPlugin(){
  if(!gateway)throw Error("Connect the LuqMind API gateway to use chat and remote plugins.")
  const auth=token||await ensureSession()
  const response=await fetch(gateway+"/v1/plugins/connect",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({plugin_id:pluginId,url:pluginUrl,token:pluginToken})})
  const data=await response.json();if(!response.ok)throw Error(data.error?.message||"Plugin connection failed")
  setPluginMessage(JSON.stringify(data,null,2));await loadPlugins(auth)
 }
 async function disconnectPlugin(){
  const auth=token||await ensureSession()
  const response=await fetch(gateway+"/v1/plugins/disconnect",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+auth},body:JSON.stringify({plugin_id:pluginId})})
  const data=await response.json();if(!response.ok)throw Error(data.error?.message||"Plugin disconnect failed")
  setPluginMessage(JSON.stringify(data,null,2));await loadPlugins(auth)
 }
 async function connectRoblox(){
  if(!gateway)throw Error("The Roblox Studio Bridge needs the LuqMind API gateway.")
  const auth=token||await ensureSession()
  const result=await fetch(gateway+"/v1/plugins/roblox-studio-bridge.zip",{headers:{Authorization:"Bearer "+auth}})
  if(!result.ok)throw Error("Could not download Roblox bridge")
  const blob=await result.blob(),url=URL.createObjectURL(blob),a=document.createElement("a")
  a.href=url;a.download="LuqMind-Roblox-Studio-Bridge.zip";a.click();URL.revokeObjectURL(url)
 }
 function newChat(){setMessages([initial]);setConversationId(makeId());setActivity([]);setPluginsOpen(false);setMobileMenu(false);inputRef.current?.focus()}
 function openPlugins(){setPluginsOpen(true);if(!gateway){setPluginMessage("Remote plugins need a tool gateway. Local model chat does not.");return}void (async()=>{const auth=token||await ensureSession();await loadPlugins(auth)})()}
 if(!OFFLINE_MODE&&authChecking)return <main className="auth-screen"><section className="auth-card"><div className="auth-logo"><Sparkles size={22}/></div><div className="eyebrow">LUQMIND ACCOUNT</div><h1>Checking your session</h1><p>Verifying your sign-in before opening the workspace…</p></section></main>;
 if(!OFFLINE_MODE&&(!token||!authUser))return <main className="auth-screen"><section className="auth-card"><div className="auth-logo"><Sparkles size={22}/></div><div className="eyebrow">LUQMIND ACCOUNT</div><h1>{authMode==="login"?"Welcome back":"Create your account"}</h1><p>Sign in to open your AI workspace.</p><form onSubmit={event=>{event.preventDefault();void authenticate()}}><label>Username</label><input autoComplete="username" value={authUsername} onChange={event=>setAuthUsername(event.target.value)} placeholder="3–32 characters" required minLength={3} maxLength={32} pattern="[A-Za-z0-9_-]{3,32}" title="Use 3–32 letters, numbers, underscores or hyphens."/><label>Password</label><input type="password" autoComplete={authMode==="login"?"current-password":"new-password"} value={authPassword} onChange={event=>setAuthPassword(event.target.value)} placeholder="At least 10 characters" required minLength={10}/>{authError&&<div className="auth-error">{authError}</div>}<button className="primary-button auth-submit" disabled={authBusy||status==="Connecting"}>{authBusy?"Please wait…":authMode==="login"?"Sign in":"Create account"}</button></form><button className="auth-switch" onClick={()=>{setAuthMode(authMode==="login"?"register":"login");setAuthError("")}}>{authMode==="login"?"New to LuqMind? Create an account":"Already registered? Sign in"}</button><div className="auth-gateway">{status==="Ready"?"API connected":status==="Local model unavailable"?"API connected · LuqMind model missing":status==="Connecting"?"Connecting to LuqMind API…":"API offline"}</div>{status!=="Ready"&&<div className="gateway-entry"><label>API URL</label><input value={gatewayDraft} onChange={event=>setGatewayDraft(event.target.value)} placeholder="https://your-luqmind-api.example"/><button className="secondary-button" onClick={()=>void saveGateway()}>Connect API</button></div>}</section></main>;
 return <div className="app-shell">
  <aside className={"history-sidebar "+(mobileMenu?"mobile-open":"")}>
   <div className="side-brand"><span className="logo-mark"><Sparkles size={17}/></span><b>LuqMind</b><button className="icon-btn mobile-close" onClick={()=>setMobileMenu(false)}><X size={17}/></button></div>
   <button className="new-chat" onClick={newChat}><Plus size={17}/> New chat</button>
   <div className="side-section">CHATS {historyLoading?"· LOADING":""}</div>
   <div className="chat-history-list">{chatHistory.length===0?<div className="chat-history-empty">Your saved chats will appear here.</div>:chatHistory.map(chat=><div className={"chat-history-row "+(conversationId===chat.id?"active":"")} key={chat.id}><button className="chat-history-open" onClick={()=>void openConversation(chat.id).catch(error=>setAuthError(String(error)))} title={chat.title}>{chat.title}</button><button className="chat-history-delete" onClick={()=>void deleteConversation(chat.id).catch(error=>setAuthError(String(error)))} title="Delete chat">×</button></div>)}</div>
   <div className="side-section">WORKSPACE</div>
   <button className={"side-link "+(activePage==="voice"?"active":"")} onClick={()=>{setActivePage("voice");setMobileMenu(false)}}><Headphones size={16}/> Voice chat</button>
   <button className="side-link" onClick={()=>{setActivePage("chat");setMobileMenu(false)}}><Sparkles size={16}/> Chat</button>
   <button className="side-link" onClick={openPlugins}><Plug size={16}/> Connected plugins</button>{!OFFLINE_MODE&&<button className="side-link" onClick={()=>{setAuthError("");setApiOpen(true);void loadApiKeys().catch(error=>setAuthError(String(error)))}}><KeyRound size={16}/> API Manager</button>}
   <button className="side-link" onClick={()=>{setSettingsOpen(true);void loadLocalModels().catch(error=>setAuthError(String(error)))}}><Settings2 size={16}/> Settings</button>
   <div className="side-spacer"/>
   <div className="side-status"><i className={status==="Ready"||status==="Local model ready"?"online":""}/>{status==="Ready"?"LuqMind is ready":status}</div>
   <div className="side-foot">{authUser?.username||"Account"} · LuqMind</div>
  </aside>
  {mobileMenu&&<button className="mobile-backdrop" onClick={()=>setMobileMenu(false)} aria-label="Close menu"/>}
  {activePage==="voice"?<main className="voice-page">
   <header className="voice-topbar"><button className="icon-btn" onClick={()=>setActivePage("chat")} aria-label="Back to chat"><ArrowUp size={17}/></button><div className="voice-top-title"><span className="logo-dot"><Sparkles size={13}/></span><strong>LuqMind Voice</strong></div><button className="icon-btn" onClick={()=>setSettingsOpen(true)} aria-label="Voice settings"><Settings2 size={17}/></button></header>
   <section className="voice-stage"><div className="voice-brand-mark"><Sparkles size={22}/></div><span className="eyebrow">LUQMIND VOICE</span><h1>Talk naturally.</h1><p className="voice-subtitle">Speak to LuqMind. It listens, thinks, and answers out loud.</p>
    <div className={"voice-orb "+(voiceListening?"listening":busy?"thinking":"")}><button className="voice-mic-button" onClick={()=>{if(voiceListening){recognitionRef.current?.stop();setVoiceListening(false);setVoiceNotice("Microphone paused")}else startVoiceChat()}} disabled={busy} aria-label={voiceListening?"Stop listening":"Start voice chat"}><Mic size={42}/></button></div>
    <div className="voice-state">{voiceListening?"Listening…":busy?"LuqMind is thinking…":voiceNotice||"Tap the microphone and start talking"}</div>
    {voiceGender==="male"&&!availableVoices.some(voice=>/male|man|david|mark|daniel|james|alex|fred|thomas|oliver|aaron|guy|lee|jorge/i.test(voice.name))&&<p className="voice-hint">No clearly labelled male voice is installed. LuqMind lowers the pitch; install a male voice in your device text-to-speech settings or choose one under Installed voice.</p>}
    <div className="voice-hint">{status==="Ready"?"Connected to LuqMind":"LuqMind · "+status}</div>
    <div className="voice-options"><label>Voice type<select value={voiceGender} onChange={event=>{const value=event.target.value as "female"|"male";setVoiceGender(value);localStorage.setItem("luqmind_voice_gender",value);setSelectedVoiceURI("");localStorage.removeItem("luqmind_voice_uri")}}><option value="female">Female</option><option value="male">Male</option></select></label><label>Installed voice<select value={selectedVoiceURI} onChange={event=>{setSelectedVoiceURI(event.target.value);localStorage.setItem("luqmind_voice_uri",event.target.value)}}><option value="">Automatic ({voiceGender})</option>{availableVoices.map(voice=><option key={voice.voiceURI} value={voice.voiceURI}>{voice.name} · {voice.lang}</option>)}</select></label><label>Tone<select value={String(voiceTone)} onChange={event=>{const value=Number(event.target.value);setVoiceTone(value);localStorage.setItem("luqmind_voice_tone",String(value))}}><option value="0.8">Soft</option><option value="1">Natural</option><option value="1.2">Bright</option><option value="1.4">Deep</option></select></label><label className="voice-speed">Speed <span>{voiceRate.toFixed(1)}x</span><input type="range" min="0.7" max="1.3" step="0.1" value={voiceRate} onChange={event=>{const value=Number(event.target.value);setVoiceRate(value);localStorage.setItem("luqmind_voice_rate",String(value))}}/></label><button className="secondary-button" onClick={()=>speakMessage("Hello! I am LuqMind. What would you like to talk about?")}><Volume2 size={14}/> Test voice</button></div>
    <div className="voice-recent">{messages.filter(item=>item.id!=="welcome"&&item.content).slice(-4).map(item=><article className={"voice-bubble "+item.role} key={item.id}><span>{item.role==="assistant"?"LUQMIND":"YOU"}</span><p>{item.content}</p>{item.role==="assistant"&&<button onClick={()=>speakMessage(item.content)}><Volume2 size={13}/> Play</button>}</article>)}</div>
   </section>
  </main>:<main className="chat-app">
   <header className="chat-topbar"><button className="icon-btn menu-toggle" onClick={()=>setMobileMenu(true)}><Menu size={19}/></button><div className="model-select"><span className="logo-dot"><Sparkles size={13}/></span><strong>LuqMind</strong><span className="model-version">Model</span><ChevronDown size={14}/></div><div className="topbar-actions"><span className="connection-state"><i className={status==="Ready"||status==="Local model ready"?"online":""}/>{status}</span><button className="icon-btn" onClick={()=>setSettingsOpen(true)} title="Voice settings" aria-label="Voice settings"><Settings2 size={17}/></button><button className="icon-btn" onClick={()=>{setVoiceEnabled(value=>{voiceReplyRef.current=!value;return !value});if(voiceEnabled){window.speechSynthesis?.cancel();setVoiceNotice("")}}} title={voiceEnabled?"Turn off spoken replies":"Turn on spoken replies"} aria-label={voiceEnabled?"Turn off spoken replies":"Turn on spoken replies"}>{voiceEnabled?<Volume2 size={17}/>:<VolumeX size={17}/>}</button><button className="icon-btn" onClick={openPlugins} title="Plugins"><Plug size={17}/></button>{!OFFLINE_MODE&&<><button className="icon-btn" onClick={()=>{setApiOpen(true);void loadApiKeys().catch(error=>setAuthError(String(error)))}} title="API Manager"><KeyRound size={17}/></button><button className="icon-btn" onClick={()=>void signOut()} title="Sign out"><LogOut size={17}/></button></>}</div></header>
   <section className="conversation">
    {messages.length===1&&<div className="hero"><div className="hero-mark"><Sparkles size={25}/></div><h1>What can I help you with?</h1><p>{status==="Local model unavailable"?"Chat runs on LuqMind's own trained model. No external AI provider is used.":"Ask naturally. I'll choose the tools I need."}</p><div className="suggestions"><button onClick={()=>setPrompt("Build me a responsive website and show me a preview.")}><FileCode2 size={16}/> Build a website</button><button onClick={()=>setPrompt("Create a 3D low-poly character model.")}><Sparkles size={16}/> Create a 3D model</button><button onClick={()=>setPrompt("Help me build a game with sound effects.")}><Activity size={16}/> Make a game</button></div></div>}
    <div className="messages">
     {messages.slice(messages.length===1?1:1).map(message=><article className={"message "+message.role} key={message.id}>
      <div className="avatar">{message.role==="assistant"?<Sparkles size={16}/>:<span>Y</span>}</div>
      <div className="message-body">{message.role==="assistant"?<div className="message-name">LuqMind</div>:null}<div className="message-content">{message.content|| (busy&&message.role==="assistant"?"Thinking…":"")}{busy&&message.role==="assistant"&&message.id===messages[messages.length-1]?.id&&message.content?<span className="typing-cursor">▍</span>:null}</div>{message.role==="assistant"&&message.content&&<button className="secondary-button" style={{marginTop:8}} onClick={()=>speakMessage(message.content)}><Volume2 size={14}/> Speak</button>}
       {message.question&&<button className="secondary-button" aria-label="Skip question and continue" title="Skip this question and continue with sensible defaults" onClick={()=>void send("Skip that question. Continue the original request using sensible defaults and your best judgement.")} disabled={busy}>× Skip question</button>}
       {message.artifacts?.map((item,index)=><div className="artifact-card" key={item.url||item.name+index}><div className="artifact-icon"><FileCode2 size={18}/></div><div className="artifact-meta">{item.kind==="html"?<button className="artifact-name-button" style={{background:"none",border:0,padding:0,color:"inherit",font:"inherit",textAlign:"left",cursor:"pointer"}} onClick={()=>setPreview(item)}>{item.name}</button>:<b>{item.name}</b>}<span>{item.kind==="html"?"HTML preview · click name to open sandbox preview":item.kind==="audio"?"Generated sound":"Generated file"}</span></div>{item.kind==="html"?<button onClick={()=>setPreview(item)}>Preview</button>:null}{item.audio?<audio controls src={item.audio}/>:null}{item.image?<img src={item.image} alt={item.name} style={{display:"block",width:"100%",maxHeight:280,objectFit:"contain",borderRadius:10,marginTop:8,background:"#111"}}/>:null}{item.url?<button className="artifact-download" title="Download file" onClick={()=>void downloadArtifact(item,true)}><Download size={15}/></button>:null}</div>)}
      </div>
     </article>)}
    </div>
    {activity.length>0&&<div className="activity-feed"><Activity size={14}/><div>{activity.slice(-3).map((item,index)=><div key={index}>{item}</div>)}</div></div>}{voiceNotice&&<div className="activity-feed"><Volume2 size={14}/><div>{voiceNotice}</div></div>}
    <div ref={endRef}/>
   </section>
   <footer className="composer-wrap"><div className="composer"><textarea ref={inputRef} value={prompt} onChange={event=>setPrompt(event.target.value)} onKeyDown={event=>{if(event.key==="Enter"&&!event.shiftKey){event.preventDefault();void send()}}} placeholder="Message LuqMind…" rows={1}/><div className="composer-tools"><span><label className="attach-button" htmlFor="luqmind-file-input" role="button" tabIndex={0} onKeyDown={event=>{if(event.key==="Enter"||event.key===" "){event.preventDefault();fileInputRef.current?.click()}}}><Paperclip size={15}/> Attach files or images</label><span>Tools are selected automatically</span><input id="luqmind-file-input" ref={fileInputRef} className="file-input-hidden" type="file" multiple accept="image/*,.pdf,.xlsx,.xlsm,.docx,.pptx,.zip,.txt,.md,.py,.js,.ts,.tsx,.jsx,.json,.jsonl,.yaml,.yml,.toml,.ini,.lua,.luau,.go,.rs,.swift,.html,.css,.xml,.csv,.log,.eng,.sql,.obj,.glb,.mtl" onChange={event=>{setSelectedFiles(current=>[...current,...Array.from(event.target.files||[])]);event.target.value=""}}/></span><button className={"send-button"+(voiceListening?" listening":"")} onClick={startVoiceChat} disabled={busy||!gateway||!token||!authUser} aria-label={voiceListening?"Listening for your voice":"Start voice chat"} title={voiceListening?"Listening…":"Talk to LuqMind"}><Mic size={16}/></button><button className="send-button" onClick={()=>void send()} disabled={busy||(!prompt.trim()&&!selectedFiles.length)||!gateway||!token||!authUser} aria-label="Send message">{busy?<Square size={15}/>:<ArrowUp size={18}/>}</button></div></div>{selectedFiles.length>0&&<div className="selected-files">{selectedFiles.map((file,index)=><span key={index}>{file.name}<button onClick={()=>setSelectedFiles(current=>current.filter((_,i)=>i!==index))}>×</button></span>)}</div>}<p className="composer-note">{status==="Local model unavailable"?"API URL connected successfully. The AI model checkpoint is not loaded yet, so chat will start after model training finishes and the gateway restarts.":status==="Gateway offline"?"The API gateway is offline. Add its public HTTPS URL in Settings and tap Connect & check.":"LuqMind can make mistakes. Check important information."}</p></footer>
  </main>}
  {apiOpen&&<div className="modal-backdrop" onClick={()=>setApiOpen(false)}><section className="plugins-modal api-manager" onClick={event=>event.stopPropagation()}><div className="modal-heading"><div><span className="eyebrow">DEVELOPER TOOLS</span><h2>API Manager</h2></div><button className="icon-btn" onClick={()=>setApiOpen(false)}><X size={18}/></button></div><p className="modal-copy">Create separate keys for your apps and games. Each key is shown only once. Keep it secret and send it as a Bearer token.</p><div className="field"><label>Key name</label><input value={keyName} onChange={event=>setKeyName(event.target.value)} placeholder="My game"/></div><div className="field"><label>Model</label><select value={selectedModel} onChange={event=>setSelectedModel(event.target.value)}>{availableModels.map(model=><option value={model} key={model}>{model}</option>)}</select><span className="field-hint">Only models installed on this API server are selectable.</span></div><button className="primary-button" disabled={keyBusy||!keyName.trim()} onClick={()=>void createApiKey().catch(error=>setAuthError(String(error)))}>{keyBusy?"Creating…":"Create REST API key"}</button>{newApiKey&&<div className="new-key"><b>Copy this key now — it will not be shown again.</b><code>{newApiKey}</code><button className="secondary-button" onClick={()=>void navigator.clipboard.writeText(newApiKey)}>Copy key</button><p>Use header: Authorization: Bearer YOUR_KEY</p></div>}<div className="key-list"><h3>Your API keys</h3>{apiKeys.length===0?<p className="modal-copy">No keys yet.</p>:apiKeys.map(key=><div className="key-row" key={key.id}><div><b>{key.name}</b><span>{key.prefix}… · {key.model}</span></div><button className="secondary-button" onClick={()=>void revokeApiKey(key.id).catch(error=>setAuthError(String(error)))}>Revoke</button></div>)}</div>{authError&&<div className="auth-error">{authError}</div>}<div className="modal-bottom"><button className="secondary-button" onClick={()=>void loadApiKeys().catch(error=>setAuthError(String(error)))}>Refresh</button><button className="primary-button" onClick={()=>setApiOpen(false)}>Done</button></div><p className="modal-copy">Endpoint: <code>{gateway}/v1/chat/completions</code>. A key authenticates to the configured LuqMind inference server; it does not create hosting.</p></section></div>}
  {settingsOpen&&<div className="modal-backdrop" onClick={()=>setSettingsOpen(false)}><section className="plugins-modal" onClick={event=>event.stopPropagation()}><div className="modal-heading"><div><span className="eyebrow">LUQMIND</span><h2>Settings</h2></div><button className="icon-btn" onClick={()=>setSettingsOpen(false)}><X size={18}/></button></div><p className="modal-copy">LuqMind is the primary assistant and runs its own trained checkpoint. OpenAI gpt-oss runs locally through Ollama as a private helper only when LuqMind detects a suspicious reply or needs planning help. Clean replies skip helper review to stay fast. LuqMind always writes the final answer and controls every tool action. Image and document uploads support files up to 24 MB. Local Qwen-VL is used only for image understanding; OCR is also available where installed.</p><div className="field"><label>Voice chat</label><p className="modal-copy">Talk to LuqMind using your microphone. LuqMind replies aloud using your device voices. Voice input requires browser microphone permission.</p><div className="row"><label>Voice type<select value={voiceGender} onChange={event=>{const value=event.target.value as "female"|"male";setVoiceGender(value);localStorage.setItem("luqmind_voice_gender",value)}}><option value="female">Female</option><option value="male">Male</option></select></label><label>Speaking tone<select value={String(voiceTone)} onChange={event=>{const value=Number(event.target.value);setVoiceTone(value);localStorage.setItem("luqmind_voice_tone",String(value))}}><option value="0.8">Soft</option><option value="1">Natural</option><option value="1.2">Bright</option><option value="1.4">Deep / expressive</option></select></label></div><label>Speaking speed: {voiceRate.toFixed(1)}x<input type="range" min="0.7" max="1.3" step="0.1" value={voiceRate} onChange={event=>{const value=Number(event.target.value);setVoiceRate(value);localStorage.setItem("luqmind_voice_rate",String(value))}}/></label><div className="row"><button className="secondary-button" onClick={()=>speakMessage("Hello! I am LuqMind. How can I help you?")}>Test voice</button><button className="secondary-button" onClick={startVoiceChat}><Mic size={14}/> Start voice chat</button></div></div><div className="field"><label>Local ONNX model library</label><p className="modal-copy">Upload models you already have: text AI, 3D, or audio. Files are stored on this server (up to 2 GB each). 3D uploads are automatically discovered by LuqMind's local ONNX mesh adapter. It supports byte-token OBJ transformers, text-to-OBJ outputs, and point-cloud outputs; unsupported model contracts are reported without using an external 3D API. AI and audio ONNX files still need their own model-specific adapters.</p><div className="row"><label className="secondary-button">Upload AI .onnx<input type="file" accept=".onnx,application/octet-stream" hidden disabled={!!modelUploadBusy} onChange={event=>{const file=event.target.files?.[0];if(file)void uploadLocalModel(file,"ai").catch(error=>setAuthError(String(error)));event.target.value=""}}/></label><label className="secondary-button">Upload 3D .onnx<input type="file" accept=".onnx,application/octet-stream" hidden disabled={!!modelUploadBusy} onChange={event=>{const file=event.target.files?.[0];if(file)void uploadLocalModel(file,"3d").catch(error=>setAuthError(String(error)));event.target.value=""}}/></label><label className="secondary-button">Upload audio .onnx<input type="file" accept=".onnx,application/octet-stream" hidden disabled={!!modelUploadBusy} onChange={event=>{const file=event.target.files?.[0];if(file)void uploadLocalModel(file,"audio").catch(error=>setAuthError(String(error)));event.target.value=""}}/></label></div>{modelUploadBusy&&<p className="modal-copy">Uploading {modelUploadBusy} model… Keep this window open.</p>}{localModels.length===0?<p className="modal-copy">No ONNX models uploaded yet.</p>:localModels.map(model=><div className="key-row" key={model.kind+model.filename}><div><b>{model.filename}</b><span>{model.kind.toUpperCase()} · {(model.size_bytes/1048576).toFixed(1)} MB · stored locally{model.kind==="3d"?" · local ONNX mesh adapter":""}</span></div><button className="secondary-button" onClick={()=>void deleteLocalModel(model.kind,model.filename).catch(error=>setAuthError(String(error)))}>Delete</button></div>)}<button className="secondary-button" onClick={()=>void loadLocalModels().catch(error=>setAuthError(String(error)))}>Refresh model list</button></div><div className="field"><label>Public LuqMind API URL</label><input value={gatewayDraft} onChange={event=>setGatewayDraft(event.target.value)} placeholder="https://your-luqmind-gateway.trycloudflare.com"/><span className="field-hint">Paste the public HTTPS API URL. A trailing /health is accepted. The app checks the URL before replacing the active connection.</span></div>{authError&&<div className="auth-error">{authError}</div>}<div className="modal-bottom"><button className="secondary-button" onClick={()=>void saveGateway()}>Connect & check</button><button className="secondary-button" onClick={()=>{localStorage.removeItem("luqmind_token");setToken("");setStatus("Session renews on next chat")}}>Reset session</button><button className="primary-button" onClick={()=>setSettingsOpen(false)}>Done</button></div><p className="modal-copy">A REST API key authenticates requests to a running API; it cannot host the model by itself. It does not host the model by itself. <a href="https://github.com/luqmaan1007-collab/LuqBr/blob/feat/luqmind-v1-runtime/LuqMind/docs/API.md" target="_blank" rel="noreferrer">Read API docs</a>.</p></section></div>}
  {pluginsOpen&&<div className="modal-backdrop" onClick={()=>setPluginsOpen(false)}><section className="plugins-modal" onClick={event=>event.stopPropagation()}><div className="modal-heading"><div><span className="eyebrow">EXTEND LUQMIND</span><h2>Connected plugins</h2></div><button className="icon-btn" onClick={()=>setPluginsOpen(false)}><X size={18}/></button></div><p className="modal-copy">LuqMind only sees tools from plugins you connect. Roblox is not a chat destination or separate workspace.</p><div className="plugin-row"><div className="plugin-symbol"><Plug size={18}/></div><div className="plugin-copy"><b>Roblox Studio Bridge</b><span>Install the bridge plugin in Roblox Studio. LuqMind can then use its connected tools when you ask.</span></div><button className="plugin-action" onClick={()=>void connectRoblox().catch(error=>alert(String(error)))}><Download size={14}/> Get bridge</button></div>{plugins.filter(plugin=>plugin.id!=="roblox-studio-bridge").map(plugin=><div className="plugin-row" key={plugin.id}><div className="plugin-symbol"><Plug size={18}/></div><div className="plugin-copy"><b>{plugin.name}</b><span>{plugin.description}</span></div><span className={plugin.connected?"plugin-connected":"plugin-disconnected"}>{plugin.connected?"Connected":"Not connected"}</span></div>)}<div className="plugin-row"><div className="plugin-copy"><b>Connect an MCP plugin</b><span>Choose a preinstalled GitHub, Blender or custom MCP connector, then enter its HTTPS MCP endpoint and access token. Connected tools are discovered and made available to LuqBot.</span><select value={pluginId} onChange={event=>setPluginId(event.target.value)}><option value="github-mcp">GitHub MCP</option><option value="blender-mcp">Blender MCP</option><option value="custom-mcp">Custom MCP Server</option></select><input value={pluginUrl} onChange={event=>setPluginUrl(event.target.value)} placeholder="MCP server URL"/><input type="password" value={pluginToken} onChange={event=>setPluginToken(event.target.value)} placeholder="Optional plugin token"/><div className="row"><button className="secondary-button" onClick={()=>void connectPlugin().catch(error=>setPluginMessage(String(error)))}>Connect plugin</button><button className="secondary-button" onClick={()=>void disconnectPlugin().catch(error=>setPluginMessage(String(error)))}>Disconnect</button></div>{pluginMessage&&<pre className="log">{pluginMessage}</pre>}</div></div><div className="modal-bottom"><button className="secondary-button" onClick={()=>void loadPlugins()}>Refresh connections</button><button className="primary-button" onClick={()=>setPluginsOpen(false)}>Done</button></div></section></div>}
  {preview&&<div className="preview-backdrop"><div className="preview-window"><div className="preview-title"><b>{preview.name}</b><button className="icon-btn" onClick={()=>setPreview(null)}><X size={17}/></button></div><iframe title="HTML artifact preview" sandbox="allow-scripts" srcDoc={preview.html||"<p>No inline HTML preview was included. Download the generated artifact to open it.</p>"}/></div></div>}
 </div>
}
