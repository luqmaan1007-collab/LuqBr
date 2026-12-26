import * as ort from "onnxruntime-web"

type ModelMetadata={config:{block_size:number,vocab_size?:number}}
type ChatMessage={role:"system"|"user"|"assistant",content:string}

let sessionPromise:Promise<{session:ort.InferenceSession,metadata:ModelMetadata}>|null=null

const START=257,SEP=258,END=259,SUFFIX=260,EOS=256
const base=import.meta.env.BASE_URL+"models/luqmind-v1/"

async function loadModel(){
 if(!sessionPromise){
  sessionPromise=(async()=>{
   const response=await fetch(base+"model.json")
   if(!response.ok)throw new Error("The LuqMind browser model is not deployed yet.")
   const metadata=await response.json() as ModelMetadata
   ort.env.wasm.numThreads=1
   const session=await ort.InferenceSession.create(base+"luqmind.onnx",{executionProviders:["wasm"],graphOptimizationLevel:"all"})
   return {session,metadata}
  })().catch(error=>{sessionPromise=null;throw error})
 }
 return sessionPromise
}

export async function localModelAvailable(){
 try{const response=await fetch(base+"model.json",{method:"HEAD",cache:"no-store"});return response.ok}catch{return false}
}

function encode(messages:ChatMessage[]){
 const tokens:number[]=[]
 for(const message of messages.slice(-12)){
  tokens.push(START,...new TextEncoder().encode(message.role),SEP,...new TextEncoder().encode(message.content),END)
 }
 tokens.push(START,...new TextEncoder().encode("assistant"),SEP)
 return tokens
}

function sample(logits:Float32Array,offset:number,vocab:number){
 const candidates:{id:number,score:number}[]=[]
 for(let id=0;id<vocab;id++)candidates.push({id,score:logits[offset+id]})
 candidates.sort((a,b)=>b.score-a.score)
 const top=candidates.slice(0,Math.min(40,candidates.length))
 const max=top[0]?.score||0
 const weights=top.map(item=>Math.exp((item.score-max)/0.85))
 const total=weights.reduce((sum,value)=>sum+value,0)
 let pick=Math.random()*total
 for(let index=0;index<top.length;index++){pick-=weights[index];if(pick<=0)return top[index].id}
 return top[0]?.id??EOS
}

export async function generateLocalReply(messages:ChatMessage[],maxTokens=220){
 const {session,metadata}=await loadModel()
 const blockSize=Math.max(16,metadata.config.block_size)
 const vocab=metadata.config.vocab_size||261
 const tokens=encode([{role:"system",content:"You are LuqMind. Always reply in the same natural language as the latest user message. Never switch languages randomly. Be clear and honest. This is a small experimental local model."},...messages])
 const outputBytes:number[]=[]
 for(let step=0;step<Math.max(1,Math.min(maxTokens,384));step++){
  const input=tokens.slice(-blockSize)
  const tensor=new ort.Tensor("int64",BigInt64Array.from(input,value=>BigInt(value)),[1,input.length])
  const result=await session.run({input_ids:tensor})
  const logits=result.logits
  if(!logits)throw new Error("The local model returned no logits.")
  const data=logits.data as Float32Array
  const sequence=logits.dims[1]
  const token=sample(data,(sequence-1)*vocab,vocab)
  if([START,SEP,END,SUFFIX,EOS].includes(token))break
  tokens.push(token)
  if(token<=255)outputBytes.push(token)
 }
 return new TextDecoder().decode(new Uint8Array(outputBytes))
}

export function generateMiniAudio(prompt:string,duration=2.8){
 const rate=22050,count=Math.floor(rate*Math.max(0.3,Math.min(duration,6)))
 const lower=prompt.toLowerCase()
 const style=lower.includes("laser")||lower.includes("zap")?"laser":lower.includes("rain")?"rain":lower.includes("bell")||lower.includes("chime")?"bell":lower.includes("whoosh")||lower.includes("wind")?"whoosh":lower.includes("explosion")||lower.includes("impact")?"impact":"synth"
 const bytes=new ArrayBuffer(44+count*2),view=new DataView(bytes)
 const write=(offset:number,value:string)=>{for(let i=0;i<value.length;i++)view.setUint8(offset+i,value.charCodeAt(i))}
 write(0,"RIFF");view.setUint32(4,36+count*2,true);write(8,"WAVE");write(12,"fmt ");view.setUint32(16,16,true);view.setUint16(20,1,true);view.setUint16(22,1,true);view.setUint32(24,rate,true);view.setUint32(28,rate*2,true);view.setUint16(32,2,true);view.setUint16(34,16,true);write(36,"data");view.setUint32(40,count*2,true)
 let phase=0,low=0
 for(let i=0;i<count;i++){
  const t=i/rate,p=i/Math.max(1,count-1),noise=Math.random()*2-1
  let value=0
  if(style==="laser"){phase+=2*Math.PI*(1000*Math.exp(-4*p)+70)/rate;value=Math.sin(phase)*Math.exp(-2.8*p)+noise*.08*Math.exp(-8*p)}
  else if(style==="rain"){low=low*.94+noise*.06;value=low*.22+noise**9*.45}
  else if(style==="bell"){phase+=2*Math.PI*660/rate;value=(Math.sin(phase)+.45*Math.sin(phase*1.5)+.2*Math.sin(phase*2))*Math.exp(-3.8*p)}
  else if(style==="whoosh"){phase+=2*Math.PI*(420-250*p)/rate;value=(low=low*.92+noise*.08)*Math.sin(Math.PI*p)*.6+Math.sin(phase)*Math.sin(Math.PI*p)*.3}
  else if(style==="impact"){phase+=2*Math.PI*(120-70*p)/rate;value=(Math.sin(phase)+noise*.45*Math.exp(-10*p))*Math.exp(-7*p)}
  else{phase+=2*Math.PI*(320+220*Math.sin(p*6.28))/rate;value=(Math.sin(phase)+.25*Math.sin(phase*2)+noise*.12)*Math.min(1,p*16)*Math.exp(-1.5*p)}
  const fade=Math.min(1,i/(rate*.012),(count-i)/(rate*.07))
  view.setInt16(44+i*2,Math.max(-32767,Math.min(32767,Math.round(value*fade*.78*32767))),true)
 }
 const blob=new Blob([bytes],{type:"audio/wav"})
 return {name:"luqmind-mini-audio.wav",url:URL.createObjectURL(blob),style}
}
