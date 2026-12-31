import Foundation
import Darwin

final class OutputCollector {
    private let lock = NSLock()
    private var data = Data()
    func append(_ chunk: Data) { lock.lock(); if data.count < 1_000_000 { data.append(chunk.prefix(1_000_000-data.count)) }; lock.unlock() }
    func text() -> String { lock.lock(); defer { lock.unlock() }; return String(data: data, encoding: .utf8) ?? "" }
}
func send(_ value: [String: Any]) {
    guard JSONSerialization.isValidJSONObject(value), let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]), let line = String(data: data, encoding: .utf8) else { return }
    print(line); fflush(stdout)
}
func result(_ id: Any, _ value: Any) { send(["jsonrpc":"2.0","id":id,"result":value]) }
func rpcError(_ id: Any, _ code: Int, _ message: String) { send(["jsonrpc":"2.0","id":id,"error":["code":code,"message":message]]) }
func toolText(_ value: String, _ failed: Bool = false) -> [String: Any] { ["content":[["type":"text","text":value]],"isError":failed] }

let fm = FileManager.default
let configuredRootURL = URL(fileURLWithPath:ProcessInfo.processInfo.environment["LUQENGINE_WORKSPACE"] ?? fm.currentDirectoryPath,isDirectory:true).standardizedFileURL
var root: URL {
    let marker = configuredRootURL.appendingPathComponent(".lino-app.json")
    if let data = try? Data(contentsOf:marker),
       let status = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
       let activePath = status["project"] as? String {
        let active = URL(fileURLWithPath:activePath,isDirectory:true).resolvingSymlinksInPath().standardizedFileURL
        let allowedPrefix = configuredRootURL.path.hasSuffix("/") ? configuredRootURL.path : configuredRootURL.path + "/"
        let manifest = active.appendingPathComponent("project.lino")
        if active.isFileURL,
           (active.path == configuredRootURL.path || active.path.hasPrefix(allowedPrefix)),
           fm.fileExists(atPath:manifest.path) { return active }
    }
    return configuredRootURL
}
var rootPrefix: String { root.path.hasSuffix("/") ? root.path : root.path + "/" }
let maxBytes = 2_000_000

func safeName(_ input: String, _ fallback: String) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
    let value = String(input.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }).trimmingCharacters(in: CharacterSet(charactersIn: "-_"))
    return String((value.isEmpty ? fallback : value).prefix(64))
}
func resolve(_ relative: String, missing: Bool = false) throws -> URL {
    guard !relative.isEmpty, !relative.hasPrefix("/"), !relative.contains("\0") else { throw NSError(domain:"LuqEngineMCP",code:10,userInfo:[NSLocalizedDescriptionKey:"Use a non-empty relative workspace path."]) }
    let parts = relative.split(separator:"/",omittingEmptySubsequences:false)
    guard !parts.contains(".."), !parts.contains(".") else { throw NSError(domain:"LuqEngineMCP",code:11,userInfo:[NSLocalizedDescriptionKey:"Path traversal is blocked."]) }
    guard ![".git",".ssh",".aws",".config","Library"].contains(String(parts.first ?? "")) else { throw NSError(domain:"LuqEngineMCP",code:12,userInfo:[NSLocalizedDescriptionKey:"Protected directories are not accessible."]) }
    let url = root.appendingPathComponent(relative).standardizedFileURL
    guard url.path.hasPrefix(rootPrefix) else { throw NSError(domain:"LuqEngineMCP",code:13,userInfo:[NSLocalizedDescriptionKey:"Path escapes the workspace."]) }
    if fm.fileExists(atPath:url.path) {
        let resolved = url.resolvingSymlinksInPath().standardizedFileURL
        guard resolved.path == root.path || resolved.path.hasPrefix(rootPrefix) else { throw NSError(domain:"LuqEngineMCP",code:14,userInfo:[NSLocalizedDescriptionKey:"Symlink escapes the workspace."]) }
    } else if !missing { throw NSError(domain:"LuqEngineMCP",code:15,userInfo:[NSLocalizedDescriptionKey:"File does not exist: \(relative)"]) }
    else {
        let parent = url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
        guard parent.path == root.path || parent.path.hasPrefix(rootPrefix) else { throw NSError(domain:"LuqEngineMCP",code:16,userInfo:[NSLocalizedDescriptionKey:"Parent directory escapes the workspace."]) }
    }
    return url
}
func writeFile(_ path: String, _ content: String) throws {
    guard let bytes = content.data(using:.utf8), bytes.count <= maxBytes else { throw NSError(domain:"LuqEngineMCP",code:17,userInfo:[NSLocalizedDescriptionKey:"Text files are limited to 2 MB."]) }
    let url = try resolve(path,missing:true)
    try fm.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
    try bytes.write(to:url,options:.atomic)
}
func listFiles(_ path: String) throws -> [String] {
    let folder = path.isEmpty ? root : try resolve(path)
    var isDirectory: ObjCBool = false
    guard fm.fileExists(atPath:folder.path,isDirectory:&isDirectory),isDirectory.boolValue else { throw NSError(domain:"LuqEngineMCP",code:18,userInfo:[NSLocalizedDescriptionKey:"Path is not a directory."]) }
    guard let e = fm.enumerator(at:folder,includingPropertiesForKeys:[.isRegularFileKey],options:[.skipsHiddenFiles,.skipsPackageDescendants]) else { return [] }
    let ignored:Set<String> = [".git",".build","build","node_modules","DerivedData"]
    var paths:[String] = []
    for case let url as URL in e {
        if ignored.contains(url.lastPathComponent) { e.skipDescendants(); continue }
        if (try? url.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true {
            paths.append(String(url.path.dropFirst(rootPrefix.count)))
            if paths.count >= 500 { break }
        }
    }
    return paths.sorted()
}
func runTask(_ task:String) throws -> String {
    let args:[String]
    switch task {
    case "cmake-configure": args=["cmake","-S",".","-B","build","-DCMAKE_BUILD_TYPE=Debug"]
    case "cmake-build": args=["cmake","--build","build","--config","Debug","--parallel","2"]
    case "cmake-test": args=["ctest","--test-dir","build","--output-on-failure"]
    case "swift-build": args=["swift","build","-c","debug"]
    case "godot-check": args=["godot","--headless","--path",".","--editor","--quit"]
    default: throw NSError(domain:"LuqEngineMCP",code:20,userInfo:[NSLocalizedDescriptionKey:"Allowed tasks: cmake-configure, cmake-build, cmake-test, swift-build, godot-check."])
    }
    let process=Process(), out=Pipe(), err=Pipe(), stdout=OutputCollector(), stderr=OutputCollector()
    process.executableURL=URL(fileURLWithPath:"/usr/bin/env"); process.arguments=args; process.currentDirectoryURL=root
    out.fileHandleForReading.readabilityHandler={ h in let d=h.availableData; if d.isEmpty { h.readabilityHandler=nil } else { stdout.append(d) } }
    err.fileHandleForReading.readabilityHandler={ h in let d=h.availableData; if d.isEmpty { h.readabilityHandler=nil } else { stderr.append(d) } }
    process.standardOutput=out; process.standardError=err
    try process.run()
    let deadline=Date().addingTimeInterval(180)
    while process.isRunning && Date()<deadline { Thread.sleep(forTimeInterval:0.1) }
    let timeout=process.isRunning
    if timeout { process.terminate() }
    process.waitUntilExit()
    out.fileHandleForReading.readabilityHandler=nil; err.fileHandleForReading.readabilityHandler=nil
    return "$ \(args.joined(separator:" "))\n\(timeout ? "TIMEOUT after 180 seconds" : "exit code \(process.terminationStatus)")\n\(stdout.text())\n\(stderr.text())"
}
func createGame(_ raw:String) throws -> String {
    let name=safeName(raw,"NewGame")
    let gameRoot=try resolve(name,missing:true)
    let packageID = "com.lino.games." + name.lowercased()
    let project:[String:Any]=["format":"lino-project","version":1,"name":name,"engine":"Lino","package":["identifier":packageID,"version":"1.0.0","entryScene":"Scenes/Main.luqscene"],"rendering":["pipeline":"pbr","toneMapping":"aces","shadows":true,"environmentLighting":true],"gameplay":["entryScene":"Scenes/Main.luqscene","fixedUpdateHz":60,"input":"action-map"]]
    let scene:[String:Any]=["format":"luqscene","version":1,"name":"Main","objects":[
        ["id":"camera-main","name":"Main Camera","type":"camera","position":[0,2.2,6],"target":[0,1,0]],
        ["id":"sun","name":"Sun","type":"directional_light","intensity":4.0,"shadows":true],
        ["id":"ground","name":"Ground","type":"mesh","mesh":"builtin:plane","material":["baseColor":[0.12,0.18,0.22],"metallic":0.0,"roughness":0.82]],
        ["id":"player","name":"Player","type":"character","controller":"Scripts/PlayerController.cpp","position":[0,1,0]],
        ["id":"objective","name":"First Objective","type":"trigger","position":[0,0.5,-5],"radius":1.2]
    ]]
    let pd=try JSONSerialization.data(withJSONObject:project,options:[.prettyPrinted,.sortedKeys])
    let sd=try JSONSerialization.data(withJSONObject:scene,options:[.prettyPrinted,.sortedKeys])
    try fm.createDirectory(at:gameRoot.appendingPathComponent("Scenes"),withIntermediateDirectories:true)
    try fm.createDirectory(at:gameRoot.appendingPathComponent("Scripts"),withIntermediateDirectories:true)
    try fm.createDirectory(at:gameRoot.appendingPathComponent("Assets"),withIntermediateDirectories:true)
    try pd.write(to:gameRoot.appendingPathComponent("project.lino"),options:.atomic)
    try sd.write(to:gameRoot.appendingPathComponent("Scenes/Main.luqscene"),options:.atomic)
    let controller = """
    #include <algorithm>
    namespace game {
    struct PlayerInput { float moveX; float moveY; bool jumpPressed; };
    struct PlayerState { float x=0; float y=0; float z=0; float verticalVelocity=0; bool grounded=true; };
    void updatePlayer(PlayerState& p,const PlayerInput& input,float dt) {
        const float speed=4.5f;
        p.x+=input.moveX*speed*dt; p.z+=input.moveY*speed*dt;
        if(input.jumpPressed&&p.grounded){p.verticalVelocity=5.0f;p.grounded=false;}
        p.verticalVelocity-=9.81f*dt; p.y+=p.verticalVelocity*dt;
        if(p.y<0){p.y=0;p.verticalVelocity=0;p.grounded=true;}
    }
    }
    """
    try writeGameFile(gameRoot,"Scripts/PlayerController.cpp",controller)
    let cmake = "cmake_minimum_required(VERSION 3.24)\nproject(" + name + " LANGUAGES CXX)\nadd_library(" + name + "Logic STATIC Scripts/PlayerController.cpp)\nadd_executable(Game Scripts/LinoGame.cpp)\ntarget_link_libraries(Game PRIVATE " + name + "Logic)\ntarget_compile_features(" + name + "Logic PUBLIC cxx_std_20)\ntarget_compile_features(Game PRIVATE cxx_std_20)\n"
    try writeGameFile(gameRoot,"CMakeLists.txt",cmake)
    try writeGameFile(gameRoot,"Scripts/LinoGame.cpp","#include <iostream>\nint main(){std::cout << \"Lino game booted.\\n\";return 0;}\n")
    try writeGameFile(gameRoot,"GAME_DESIGN.md","# \(name)\n\nDefine the core loop, player abilities, enemies, levels, progression, UI, audio and accessibility here.\n\n## Implementation checklist\n\n- Player movement, camera and input\n- Interaction and objective progression\n- Enemy and obstacle behaviours\n- Save/load and settings\n- UI, pause, win and game-over flows\n- Audio and asset integration\n- Build, test and platform export\n")
    try writeGameFile(gameRoot,"Assets/README.md","# Assets\n\nUse glTF 2.0 / GLB for meshes and animation, PNG/JPEG for textures, HDR for environment maps and OGG/WAV for audio. Record licences for every external asset.\n")
    try writeGameFile(gameRoot,"ASSET_LICENSES.md","# Asset licences\n\nRecord source URL, author, licence identifier and attribution requirements for every third-party asset.\n")
    try writeGameFile(gameRoot,"README.md","# \(name)\n\nLino game project scaffold. The project descriptor, starter scene and player-controller source are ready for MCP-driven development. The current engine runtime is evolving; this scaffold does not imply all scene components are executable yet.\n")
    return "Created \(name)/ with a Lino project.lino package, starter scene, player controller source, game design checklist, asset folder and licence register. Continue by implementing game systems with read_file/write_file/apply_patch, then validate with run_task."
}
func writeGameFile(_ folder:URL,_ path:String,_ content:String) throws {
    let folderPath=folder.standardizedFileURL.path
    guard folderPath.hasPrefix(rootPrefix) else { throw NSError(domain:"LuqEngineMCP",code:19,userInfo:[NSLocalizedDescriptionKey:"Game folder escapes the workspace."]) }
    let relative=String(folderPath.dropFirst(rootPrefix.count)) + "/" + path
    try writeFile(relative,content)
}

func readMainScene() throws -> (URL, [String: Any]) {
    let url = try resolve("Scenes/Main.luqscene")
    let data = try Data(contentsOf: url)
    guard let scene = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          scene["format"] as? String == "luqscene",
          var objects = scene["objects"] as? [[String: Any]] else {
        throw NSError(domain: "LuqEngineMCP", code: 40, userInfo: [NSLocalizedDescriptionKey: "Scenes/Main.luqscene is not a valid Lino scene."])
    }
    _ = objects
    return (url, scene)
}
func writeMainScene(_ url: URL, _ scene: [String: Any]) throws {
    let data = try JSONSerialization.data(withJSONObject: scene, options: [.prettyPrinted, .sortedKeys])
    guard data.count <= maxBytes else { throw NSError(domain: "LuqEngineMCP", code: 41, userInfo: [NSLocalizedDescriptionKey: "Scene file exceeds 2 MB."]) }
    try data.write(to: url, options: .atomic)
}
func vector3(_ value: Any?) -> [Double]? {
    guard let values = value as? [Any], values.count == 3 else { return nil }
    let numbers = values.compactMap { item -> Double? in
        if let number = item as? NSNumber { return number.doubleValue }
        if let number = item as? Double { return number }
        return nil
    }
    guard numbers.count == 3, numbers.allSatisfy({ $0.isFinite && abs($0) <= 1_000_000 }) else { return nil }
    return numbers
}
func sceneObjectName(_ raw: String, _ fallback: String) -> String {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let safe = String(value.filter { $0.isLetter || $0.isNumber || " _-".contains($0) }.prefix(64))
    return safe.isEmpty ? fallback : safe
}

func liveStudioCommand(_ action: String, _ arguments: [String: Any]) throws -> String {
    let statusURL = try resolve(".lino-studio.json")
    let statusData = try Data(contentsOf: statusURL)
    guard let status = try JSONSerialization.jsonObject(with: statusData) as? [String: Any],
          status["protocol"] as? String == "lino-live-editor",
          (status["version"] as? Int) == 1 else {
        throw NSError(domain:"LuqEngineMCP",code:70,userInfo:[NSLocalizedDescriptionKey:"No compatible live Lino Studio session is connected to this project. Open the project in Lino Studio first."])
    }
    let requestURL = try resolve(".lino-mcp-request.json",missing:true)
    let responseURL = try resolve(".lino-mcp-response.json",missing:true)
    guard !fm.fileExists(atPath:requestURL.path) else {
        throw NSError(domain:"LuqEngineMCP",code:71,userInfo:[NSLocalizedDescriptionKey:"Another live editor request is still being processed. Retry shortly."])
    }
    let requestID = UUID().uuidString
    var request = arguments
    request["action"] = action
    request["requestId"] = requestID
    let bytes = try JSONSerialization.data(withJSONObject:request,options:[.sortedKeys])
    try bytes.write(to:requestURL,options:.atomic)
    let deadline = Date().addingTimeInterval(12)
    while Date() < deadline {
        if let data = try? Data(contentsOf:responseURL),
           let response = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
           response["requestId"] as? String == requestID {
            try? fm.removeItem(at:responseURL)
            guard response["ok"] as? Bool == true else {
                throw NSError(domain:"LuqEngineMCP",code:72,userInfo:[NSLocalizedDescriptionKey:response["error"] as? String ?? "Live editor command failed."])
            }
            let output = try JSONSerialization.data(withJSONObject:response,options:[.prettyPrinted,.sortedKeys])
            return String(data:output,encoding:.utf8) ?? "{}"
        }
        Thread.sleep(forTimeInterval:0.05)
    }
    try? fm.removeItem(at:requestURL)
    throw NSError(domain:"LuqEngineMCP",code:73,userInfo:[NSLocalizedDescriptionKey:"Lino Studio did not respond within 12 seconds. Confirm that the editor is open and retry."])
}


func appControlCommand(_ action:String,_ arguments:[String:Any]) throws -> String {
    let statusURL = try resolve(".lino-app.json")
    let statusData = try Data(contentsOf:statusURL)
    guard let status = try JSONSerialization.jsonObject(with:statusData) as? [String:Any],
          status["protocol"] as? String == "lino-app-control",
          status["version"] as? Int == 1 else {
        throw NSError(domain:"LuqEngineMCP",code:80,userInfo:[NSLocalizedDescriptionKey:"The Lino desktop app is not connected to this project. Open it in Lino first."])
    }
    let requestURL = try resolve(".lino-app-request.json",missing:true)
    let responseURL = try resolve(".lino-app-response.json",missing:true)
    guard !fm.fileExists(atPath:requestURL.path) else {
        throw NSError(domain:"LuqEngineMCP",code:81,userInfo:[NSLocalizedDescriptionKey:"Another Lino app command is still running. Retry shortly."])
    }
    let requestID = UUID().uuidString
    var request = arguments
    request["action"] = action
    request["requestId"] = requestID
    let bytes = try JSONSerialization.data(withJSONObject:request,options:[.sortedKeys])
    try bytes.write(to:requestURL,options:.atomic)
    let deadline = Date().addingTimeInterval(180)
    while Date() < deadline {
        if let data = try? Data(contentsOf:responseURL),
           let response = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
           response["requestId"] as? String == requestID {
            try? fm.removeItem(at:responseURL)
            guard response["ok"] as? Bool == true else {
                throw NSError(domain:"LuqEngineMCP",code:82,userInfo:[NSLocalizedDescriptionKey:response["error"] as? String ?? "Lino app command failed."])
            }
            let output = try JSONSerialization.data(withJSONObject:response,options:[.prettyPrinted,.sortedKeys])
            return String(data:output,encoding:.utf8) ?? "{}"
        }
        Thread.sleep(forTimeInterval:0.06)
    }
    try? fm.removeItem(at:requestURL)
    throw NSError(domain:"LuqEngineMCP",code:83,userInfo:[NSLocalizedDescriptionKey:"Lino did not respond within 20 seconds. Confirm the app is open on this project."])
}

let tools:[[String:Any]]=[
["name":"inspect_project","description":"List files in the current game workspace or a subfolder.","inputSchema":["type":"object","properties":["path":["type":"string"]]]],
["name":"read_file","description":"Read a UTF-8 project file up to 2 MB.","inputSchema":["type":"object","properties":["path":["type":"string"]],"required":["path"]]],
["name":"write_file","description":"Atomically create or replace a UTF-8 project file up to 2 MB.","inputSchema":["type":"object","properties":["path":["type":"string"],"content":["type":"string"]],"required":["path","content"]]],
["name":"apply_patch","description":"Replace one exact text occurrence in a file; requires exactly one match.","inputSchema":["type":"object","properties":["path":["type":"string"],"oldText":["type":"string"],"newText":["type":"string"]],"required":["path","oldText","newText"]]],
["name":"create_scene","description":"Create a LuqEngine scene descriptor under Scenes/.","inputSchema":["type":"object","properties":["name":["type":"string"]],"required":["name"]]],
["name":"get_active_scene","description":"Read the main scene currently open in Lino Studio. The running C++ Studio reloads external scene-file changes automatically.","inputSchema":["type":"object","properties":[:]]],
["name":"live_studio","description":"Operate the active native C++ Studio viewport and in-memory scene. Supports inspect, viewport, camera, select, create, delete, transform, mesh_edit and animation. Requires Studio open on this project.","inputSchema":["type":"object","properties":["action":["type":"string","enum":["inspect","viewport","camera","select","create","delete","transform","mesh_edit","animation"]],"object_id":["type":"string"],"name":["type":"string"],"type":["type":"string","enum":["Cube","Sphere","Cylinder","Cone","Torus","Plane","Capsule"]],"position":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"rotation":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"scale":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"operation":["type":"string","enum":["subdivide","extrude","inset","bevel","planar_uv","add_key","play","stop","seek"]],"face":["type":"integer"],"amount":["type":"number"],"depth":["type":"number"],"time":["type":"number"]],"required":["action"]]],
["name":"app_control","description":"Control the actual running Lino desktop app: create/open projects, manage files/folders, create scenes/scripts, edit objects/transforms, switch editor panels, open Marketplace, preview, package, build/export, launch a game and stream logs to Output. Build/export invokes Lino's native dependency checks and user approval prompts. All paths stay inside the selected project.","inputSchema":["type":"object","properties":["action":["type":"string","enum":["inspect","refresh","create_project","open_project","open_file","create_file","create_folder","delete_file","rename_file","save","create_scene","create_script","package_project","set_game_brief","select_object","add_object","set_transform","preview","build","export","run_game","open_dashboard","open_marketplace","open_ai_assistant","open_build","open_export","show_console","show_inspector","set_tab","console"]],"path":["type":"string"],"newPath":["type":"string"],"content":["type":"string"],"name":["type":"string"],"type":["type":"string"],"mesh":["type":"string"],"position":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"rotation":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"scale":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"enabled":["type":"boolean"],"target":["type":"string","enum":["macOS","windows","android","iPhone","dmg","exe","apk","ipa"]],"message":["type":"string"],"language":["type":"string","enum":["cpp","cs"]],"tab":["type":"string","enum":["Viewport","Code","Game Design","Help"]]],"required":["action"]]],
["name":"create_scene_object","description":"Create a real scene object in Scenes/Main.luqscene. A running Lino C++ Studio reloads the scene automatically.","inputSchema":["type":"object","properties":["name":["type":"string"],"type":["type":"string","enum":["mesh","camera","directional_light","point_light","character","trigger","rigid_body"]],"mesh":["type":"string","enum":["cube","sphere","cylinder","cone","torus","plane","capsule"]],"position":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3]],"required":["name","type"]]],
["name":"update_scene_object","description":"Update position, rotation, scale or mesh of an object in the active main scene. Studio reloads the changed scene automatically.","inputSchema":["type":"object","properties":["object_id":["type":"string"],"name":["type":"string"],"position":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"rotation":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"scale":["type":"array","items":["type":"number"],"minItems":3,"maxItems":3],"mesh":["type":"string","enum":["cube","sphere","cylinder","cone","torus","plane","capsule"]]]]],
["name":"delete_scene_object","description":"Delete an object from the active main scene. Studio reloads the changed scene automatically.","inputSchema":["type":"object","properties":["object_id":["type":"string"],"name":["type":"string"]]]],
["name":"create_cloth_config","description":"Create a cloth config with wrinkle, wind and self-collision settings.","inputSchema":["type":"object","properties":["name":["type":"string"],"resolution":["type":"integer"],"stiffness":["type":"number"]],"required":["name"]]],
["name":"create_game_project","description":"Scaffold a LuqEngine game project with a scene, player controller, design checklist and asset/licence folders.","inputSchema":["type":"object","properties":["name":["type":"string"]],"required":["name"]]],
["name":"run_task","description":"Run an allowlisted validation task: cmake-configure, cmake-build, cmake-test, swift-build or godot-check. Arbitrary shell commands are not accepted.","inputSchema":["type":"object","properties":["task":["type":"string","enum":["cmake-configure","cmake-build","cmake-test","swift-build","godot-check"]]],"required":["task"]]]
]
func handle(_ message:[String:Any]) {
    let id=message["id"] ?? NSNull()
    guard let method=message["method"] as? String else{return}
    if method=="notifications/initialized"{return}
    if method=="initialize"{result(id,["protocolVersion":"2024-11-05","capabilities":["tools":[:]],"serverInfo":["name":"luqengine-mcp","version":"0.3.0"]]);return}
    if method=="ping"{result(id,[:]);return}
    if method=="tools/list"{result(id,["tools":tools]);return}
    if method=="resources/list"{result(id,["resources":[]]);return}
    if method=="tools/call" {
        let params=message["params"] as? [String:Any] ?? [:], name=params["name"] as? String ?? "", args=params["arguments"] as? [String:Any] ?? [:]
        do {
            switch name {
            case "inspect_project": result(id,toolText(try listFiles(args["path"] as? String ?? "").joined(separator:"\n")))
            case "read_file":
                let path=args["path"] as? String ?? "", data=try Data(contentsOf:resolve(path))
                guard data.count<=maxBytes,let content=String(data:data,encoding:.utf8) else{throw NSError(domain:"LuqEngineMCP",code:30,userInfo:[NSLocalizedDescriptionKey:"File is not UTF-8 text or exceeds 2 MB."])}
                result(id,toolText(content))
            case "write_file":
                let path=args["path"] as? String ?? ""; try writeFile(path,args["content"] as? String ?? ""); result(id,toolText("Wrote \(path)"))
            case "apply_patch":
                let path=args["path"] as? String ?? "", old=args["oldText"] as? String ?? "", new=args["newText"] as? String ?? ""
                guard !old.isEmpty else{throw NSError(domain:"LuqEngineMCP",code:31,userInfo:[NSLocalizedDescriptionKey:"oldText cannot be empty."])}
                let source=try String(contentsOf:resolve(path),encoding:.utf8), count=source.components(separatedBy:old).count-1
                guard count==1 else{throw NSError(domain:"LuqEngineMCP",code:32,userInfo:[NSLocalizedDescriptionKey:"Expected exactly one match, found \(count). No changes made."])}
                try writeFile(path,source.replacingOccurrences(of:old,with:new));result(id,toolText("Patched \(path)"))
            case "live_studio":
                let action=args["action"] as? String ?? ""
                var liveArgs=args; liveArgs.removeValue(forKey:"action")
                result(id,toolText(try liveStudioCommand(action,liveArgs)))
            case "app_control":
                let action=args["action"] as? String ?? ""
                var appArgs=args; appArgs.removeValue(forKey:"action")
                result(id,toolText(try appControlCommand(action,appArgs)))
            case "get_active_scene":
                let (_, activeScene) = try readMainScene()
                let activeData = try JSONSerialization.data(withJSONObject: activeScene, options: [.prettyPrinted, .sortedKeys])
                result(id, toolText(String(data: activeData, encoding: .utf8) ?? "{}"))
            case "create_scene_object":
                let (sceneURL, currentScene) = try readMainScene()
                var scene = currentScene
                var objects = scene["objects"] as? [[String: Any]] ?? []
                let rawType = args["type"] as? String ?? "mesh"
                let allowedTypes: Set<String> = ["mesh", "camera", "directional_light", "point_light", "character", "trigger", "rigid_body"]
                guard allowedTypes.contains(rawType) else { throw NSError(domain: "LuqEngineMCP", code: 42, userInfo: [NSLocalizedDescriptionKey: "Unsupported scene object type."]) }
                let objectName = sceneObjectName(args["name"] as? String ?? "", "Object")
                guard !objects.contains(where: { ($0["name"] as? String)?.lowercased() == objectName.lowercased() }) else { throw NSError(domain: "LuqEngineMCP", code: 43, userInfo: [NSLocalizedDescriptionKey: "An object with that name already exists."]) }
                let meshName = args["mesh"] as? String ?? "cube"
                let allowedMeshes: Set<String> = ["cube", "sphere", "cylinder", "cone", "torus", "plane", "capsule"]
                guard rawType != "mesh" || allowedMeshes.contains(meshName) else { throw NSError(domain: "LuqEngineMCP", code: 44, userInfo: [NSLocalizedDescriptionKey: "Unsupported primitive mesh."]) }
                let position = vector3(args["position"]) ?? [0, 0.5, 0]
                var object: [String: Any] = ["id": UUID().uuidString, "name": objectName, "type": rawType, "position": position, "rotation": [0, 0, 0], "scale": [1, 1, 1]]
                if rawType == "mesh" { object["mesh"] = "builtin:" + meshName }
                objects.append(object)
                scene["objects"] = objects
                try writeMainScene(sceneURL, scene)
                result(id, toolText("Created scene object \(objectName). The running Lino Studio will reload the main scene."))
            case "update_scene_object":
                let (sceneURL, currentScene) = try readMainScene()
                var scene = currentScene
                var objects = scene["objects"] as? [[String: Any]] ?? []
                let objectID = args["object_id"] as? String ?? ""
                let objectName = args["name"] as? String ?? ""
                guard !objectID.isEmpty || !objectName.isEmpty,
                      let index = objects.firstIndex(where: { (!objectID.isEmpty && ($0["id"] as? String) == objectID) || (!objectName.isEmpty && ($0["name"] as? String) == objectName) }) else {
                    throw NSError(domain: "LuqEngineMCP", code: 45, userInfo: [NSLocalizedDescriptionKey: "Provide a matching object_id or name."])
                }
                var updated = objects[index]
                for key in ["position", "rotation", "scale"] where args[key] != nil {
                    guard let values = vector3(args[key]) else { throw NSError(domain: "LuqEngineMCP", code: 46, userInfo: [NSLocalizedDescriptionKey: "\(key) must contain three finite numbers."]) }
                    updated[key] = values
                }
                if let meshName = args["mesh"] as? String {
                    let allowedMeshes: Set<String> = ["cube", "sphere", "cylinder", "cone", "torus", "plane", "capsule"]
                    guard allowedMeshes.contains(meshName) else { throw NSError(domain: "LuqEngineMCP", code: 47, userInfo: [NSLocalizedDescriptionKey: "Unsupported primitive mesh."]) }
                    updated["mesh"] = "builtin:" + meshName
                    updated["type"] = "mesh"
                }
                objects[index] = updated
                scene["objects"] = objects
                try writeMainScene(sceneURL, scene)
                result(id, toolText("Updated scene object \(updated["name"] as? String ?? objectName). The running Lino Studio will reload the main scene."))
            case "delete_scene_object":
                let (sceneURL, currentScene) = try readMainScene()
                var scene = currentScene
                var objects = scene["objects"] as? [[String: Any]] ?? []
                let objectID = args["object_id"] as? String ?? ""
                let objectName = args["name"] as? String ?? ""
                guard !objectID.isEmpty || !objectName.isEmpty,
                      let index = objects.firstIndex(where: { (!objectID.isEmpty && ($0["id"] as? String) == objectID) || (!objectName.isEmpty && ($0["name"] as? String) == objectName) }) else {
                    throw NSError(domain: "LuqEngineMCP", code: 48, userInfo: [NSLocalizedDescriptionKey: "Provide a matching object_id or name."])
                }
                let removedName = objects[index]["name"] as? String ?? objectName
                objects.remove(at: index)
                scene["objects"] = objects
                try writeMainScene(sceneURL, scene)
                result(id, toolText("Deleted scene object \(removedName). The running Lino Studio will reload the main scene."))
            case "create_scene":
                let name=safeName(args["name"] as? String ?? "Main","Main")
                let scene:[String:Any]=["format":"luqscene","version":1,"name":name,"objects":[["name":"Main Camera","type":"camera"],["name":"Key Light","type":"directional_light"],["name":"Ground","type":"mesh","mesh":"builtin:plane"]]]
                let data=try JSONSerialization.data(withJSONObject:scene,options:[.prettyPrinted,.sortedKeys])
                try writeFile("Scenes/\(name).luqscene",String(data:data,encoding:.utf8) ?? "{}");result(id,toolText("Created Scenes/\(name).luqscene"))
            case "create_cloth_config":
                let name=safeName(args["name"] as? String ?? "Cloth","Cloth"),resolution=max(4,min(256,args["resolution"] as? Int ?? 48)),stiffness=max(0.05,min(1.0,args["stiffness"] as? Double ?? 0.72))
                let config:[String:Any]=["type":"cloth","name":name,"resolution":resolution,"stiffness":stiffness,"wrinkleIntensity":0.8,"microFoldScale":18.0,"selfCollision":true,"windEnabled":true]
                let data=try JSONSerialization.data(withJSONObject:config,options:[.prettyPrinted,.sortedKeys])
                try writeFile("Assets/Cloth/\(name).cloth.json",String(data:data,encoding:.utf8) ?? "{}");result(id,toolText("Created Assets/Cloth/\(name).cloth.json"))
            case "create_game_project": result(id,toolText(try createGame(args["name"] as? String ?? "NewGame")))
            case "run_task": result(id,toolText(try runTask(args["task"] as? String ?? "")))
            default: rpcError(id,-32602,"Unknown tool: \(name)")
            }
        } catch { result(id,toolText(error.localizedDescription,true)) }
        return
    }
    rpcError(id,-32601,"Method not found: \(method)")
}
while let line=readLine() {
    guard let data=line.data(using:.utf8),let message=try? JSONSerialization.jsonObject(with:data) as? [String:Any] else{continue}
    handle(message)
}
