import SwiftUI
import AVKit
import AVFoundation
import AppKit

struct LocalAssistantView: View {
 @ObservedObject var editor: EditorModel
 @State private var endpoint="http://127.0.0.1:11434"
 @State private var model="qwen2.5:3b"
 @State private var prompt=""
 @State private var busy=false
 @State private var messages:[(String,String)]=[("assistant","I'm LuqAI. I can control playback, trim the selected clip, import media, create subtitles and export. I run through Ollama locally; no paid AI API.")]
 let system="You control a macOS video editor. For actions respond ONLY JSON: {\"action\":\"play|pause|remove_selected|trim_start|trim_end|transcribe|export|import_media\",\"args\":{\"seconds\":number}}. For normal questions respond naturally. Never claim an action happened unless requested."
 var body: some View {
  VStack(spacing:0) {
   HStack { Image(systemName:"brain.head.profile").foregroundStyle(.purple); Text("LuqAI Assistant").font(.headline); Spacer(); Text("LOCAL AI").font(.caption.bold()).foregroundStyle(.green) }.padding()
   HStack { TextField("Ollama URL",text:$endpoint); TextField("Model",text:$model).frame(width:130); Button("Connect"){ Task { await ask("Say hello.") } } }.padding(.horizontal)
   Divider()
   ScrollView { LazyVStack(alignment:.leading,spacing:10) { ForEach(Array(messages.enumerated()),id:\.offset) { _,m in HStack(alignment:.top) { Text(m.0=="user" ? "YOU" : "AI").font(.caption.bold()).foregroundStyle(m.0=="user" ? .cyan : .purple).frame(width:34); Text(m.1).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }.padding(9).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:8)) } }.padding() }
   HStack { TextField("Ask LuqAI to edit your video…",text:$prompt,axis:.vertical).textFieldStyle(.roundedBorder).lineLimit(1...4).onSubmit{Task{await submit()}}; Button { Task { await submit() } } label:{ Image(systemName:"arrow.up.circle.fill").font(.title2) }.disabled(busy || prompt.isEmpty) }.padding()
   Text("Requires Ollama running locally · no cloud AI charges").font(.caption2).foregroundStyle(.secondary).padding(.bottom,8)
  }.frame(minWidth:520,minHeight:520)
 }
 private func submit() async { let p=prompt.trimmingCharacters(in:.whitespacesAndNewlines); guard !p.isEmpty else{return}; prompt=""; messages.append(("user",p)); await ask(p) }
 private func ask(_ text:String) async {
  busy=true; defer{busy=false}
  do {
   let url=URL(string:endpoint.trimmingCharacters(in:CharacterSet(charactersIn:"/"))+"/api/chat")!
   var req=URLRequest(url:url); req.httpMethod="POST"; req.timeoutInterval=180; req.setValue("application/json",forHTTPHeaderField:"Content-Type")
   let hist=messages.suffix(12).map{["role":$0.0,"content":$0.1]}
   req.httpBody=try JSONSerialization.data(withJSONObject:["model":model,"stream":false,"messages":[["role":"system","content":system]]+hist])
   let (data,_)=try await URLSession.shared.data(for:req)
   let root=try JSONSerialization.jsonObject(with:data) as? [String:Any]
   let content=((root?["message"] as? [String:Any])?["content"] as? String) ?? "No response from local model."
   if let a=content.firstIndex(of:"{"),let b=content.lastIndex(of:"}"),let d=String(content[a...b]).data(using:.utf8),let j=try? JSONSerialization.jsonObject(with:d) as? [String:Any],let action=j["action"] as? String {
    let args=j["args"] as? [String:Any] ?? [:]
    messages.append(("assistant",await perform(action,args)))
   } else { messages.append(("assistant",content)) }
  } catch { messages.append(("assistant","Cannot connect to Ollama: \(error.localizedDescription). Install Ollama, run ollama pull qwen2.5:3b, then ollama serve.")) }
 }
 @MainActor private func perform(_ action:String,_ args:[String:Any]) async -> String {
  switch action {
  case "import_media": editor.importMedia(); return editor.status
  case "remove_selected": editor.removeSelected(); return editor.status
  case "play": editor.player.play(); return "Playback started."
  case "pause": editor.player.pause(); return "Playback paused."
  case "trim_start": guard let n=args["seconds"] as? Double else{return "Specify seconds."}; editor.updateTrim(start:n); return "Trim start set to \(n)s."
  case "trim_end": guard let n=args["seconds"] as? Double else{return "Specify seconds."}; editor.updateTrim(end:n); return "Trim end set to \(n)s."
  case "transcribe": editor.transcribeSelected(); return "Subtitle transcription started."
  case "export": editor.exportMovie(); return editor.status
  default:return "Unsupported action."
  }
 }
}

struct FootageMarketplaceView: View {
 @ObservedObject var editor:EditorModel
 @State private var query="4K slow motion"
 @State private var rows:[[String:String]]=[]
 @State private var loading=false
 @State private var status="Search Wikimedia Commons for reusable footage."
 var body:some View {
  VStack(spacing:0) {
   HStack { Image(systemName:"sparkles.rectangle.stack"); Text("Open-Licensed Footage").font(.headline); Spacer(); Text("WIKIMEDIA COMMONS").font(.caption2.bold()).foregroundStyle(.secondary) }.padding()
   HStack { TextField("4K slow motion, sports, nature…",text:$query).textFieldStyle(.roundedBorder).onSubmit{Task{await search()}}; Button("Search"){Task{await search()}}.disabled(loading) }.padding(.horizontal)
   Text("Creative Commons / public-domain video results. Check source license and attribution before publishing.").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading).padding()
   Divider()
   if loading { ProgressView("Searching…").frame(maxWidth:.infinity,maxHeight:.infinity) } else {
    List(rows.indices,id:\.self) { i in
     let r=rows[i]
     HStack {
      if let s=r["thumb"],let u=URL(string:s) { AsyncImage(url:u){$0.resizable().scaledToFill()} placeholder:{Color.gray.opacity(0.2)}.frame(width:112,height:68).clipped() }
      VStack(alignment:.leading,spacing:3) {
       Text(r["title"] ?? "Video").font(.caption.bold()).lineLimit(2)
       Text("\(r["width"] ?? "?") × \(r["height"] ?? "?") · \(r["license"] ?? "")").font(.caption2).foregroundStyle(.green)
       Text("Creator: \(r["author"] ?? "Unknown")").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
       if let s=r["page"],let u=URL(string:s){Link("Source / license",destination:u).font(.caption2)}
      }
      Spacer()
      if let s=r["download"],let u=URL(string:s){Link("Open file",destination:u)}
     }.padding(.vertical,4)
    }
   }
   Text(status).font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading).padding()
  }.frame(minWidth:650,minHeight:520)
 }
 private func search() async {
  loading=true; defer{loading=false}
  do {
   var c=URLComponents(string:"https://commons.wikimedia.org/w/api.php")!
   c.queryItems=[URLQueryItem(name:"action",value:"query"),URLQueryItem(name:"generator",value:"search"),URLQueryItem(name:"gsrsearch",value:"filetype:video "+query),URLQueryItem(name:"gsrnamespace",value:"6"),URLQueryItem(name:"gsrlimit",value:"40"),URLQueryItem(name:"prop",value:"imageinfo"),URLQueryItem(name:"iiprop",value:"url|size|extmetadata"),URLQueryItem(name:"iiurlwidth",value:"240"),URLQueryItem(name:"format",value:"json")]
   var q=URLRequest(url:c.url!); q.setValue("LuqAI-Video-Studio/1.0",forHTTPHeaderField:"User-Agent")
   let (d,_)=try await URLSession.shared.data(for:q)
   let root=try JSONSerialization.jsonObject(with:d) as? [String:Any]
   let pages=(root?["query"] as? [String:Any])?["pages"] as? [String:Any] ?? [:]
   var output:[[String:String]]=[]
   for (_,v) in pages {
    guard let p=v as? [String:Any],let title=p["title"] as? String,let info=(p["imageinfo"] as? [[String:Any]])?.first,let url=info["url"] as? String,let meta=info["extmetadata"] as? [String:Any] else{continue}
    let lic=((meta["LicenseShortName"] as? [String:Any])?["value"] as? String ?? "")
    let l=lic.lowercased()
    guard l.contains("cc0") || l.contains("cc by") || l.contains("cc-by") || l.contains("public domain") else{continue}
    let author=((meta["Artist"] as? [String:Any])?["value"] as? String ?? "Unknown").replacingOccurrences(of:"<[^>]+>",with:"",options:.regularExpression)
    let w=info["width"] as? Int ?? 0, h=info["height"] as? Int ?? 0
    let page="https://commons.wikimedia.org/wiki/"+(title.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? "")
    output.append(["title":title,"download":url,"page":page,"license":lic,"author":author,"width":"\(w)","height":"\(h)","thumb":info["thumburl"] as? String ?? ""])
   }
   rows=output.sorted{(Int($0["width"] ?? "0") ?? 0) > (Int($1["width"] ?? "0") ?? 0)}
   status="Found \(rows.count) files. 4K footage is typically at least 3840px wide; review each source page for exact license terms."
  } catch { status="Search failed: \(error.localizedDescription)" }
 }
}
