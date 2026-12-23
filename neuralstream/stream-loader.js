// Downloads model bytes in bounded chunks, then assembles them for ONNX Runtime.
export async function fetchModelInChunks(url,onProgress=()=>{},chunkSize=1048576){
 const head=await fetch(url,{method:"HEAD",cache:"no-store"});
 if(!head.ok)throw new Error("Model unavailable: HTTP "+head.status);
 const total=Number(head.headers.get("content-length"));
 if(!Number.isFinite(total)||total<=0)throw new Error("Model server did not provide Content-Length.");
 const parts=[];let received=0;
 while(received<total){
  const end=Math.min(received+chunkSize-1,total-1);
  const response=await fetch(url,{headers:{Range:"bytes="+received+"-"+end},cache:"no-store"});
  if(!response.ok)throw new Error("Model chunk failed: HTTP "+response.status);
  const bytes=new Uint8Array(await response.arrayBuffer());
  if(!bytes.length)throw new Error("Model stream ended unexpectedly.");
  parts.push(bytes);received+=bytes.length;onProgress(Math.min(received,total),total);
  if(response.status===200&&received>=total)break;
 }
 const output=new Uint8Array(parts.reduce((n,p)=>n+p.length,0));let offset=0;
 for(const part of parts){output.set(part,offset);offset+=part.length;}
 return output;
}