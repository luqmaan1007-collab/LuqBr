import Foundation

struct Tool: Encodable {
    let name: String
    let description: String
    let inputSchema: [String: AnyCodable]
}

struct AnyCodable: Encodable {
    let value: Any
    init(_ value: Any) { self.value = value }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        if let v = value as? String { try c.encode(v) }
        else if let v = value as? Bool { try c.encode(v) }
        else if let v = value as? Int { try c.encode(v) }
        else if let v = value as? [String: AnyCodable] { try c.encode(v) }
        else { try c.encodeNil() }
    }
}

func send(_ object: [String: Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
          let line = String(data: data, encoding: .utf8) else { return }
    print(line)
    fflush(stdout)
}

func result(_ id: Any, _ value: Any) {
    send(["jsonrpc":"2.0", "id":id, "result":value])
}

func error(_ id: Any, _ code: Int, _ message: String) {
    send(["jsonrpc":"2.0", "id":id, "error":["code":code,"message":message]])
}

func textContent(_ text: String, isError: Bool = false) -> [String: Any] {
    ["content":[["type":"text","text":text]], "isError":isError]
}

let tools: [[String: Any]] = [
    ["name":"create_scene", "description":"Create a starter LuqEngine scene JSON file in the current project directory.", "inputSchema":["type":"object","properties":["name":["type":"string"]],"required":["name"]]],
    ["name":"create_cloth_config", "description":"Create a procedural cloth setup with wrinkle controls and simulation parameters.", "inputSchema":["type":"object","properties":["name":["type":"string"],"resolution":["type":"integer"],"stiffness":["type":"number"]],"required":["name"]]],
    ["name":"inspect_project", "description":"List files in the current project directory.", "inputSchema":["type":"object","properties":[:]]]
]

func handle(_ message: [String: Any]) {
    let id = message["id"] ?? NSNull()
    guard let method = message["method"] as? String else { return }
    if method == "notifications/initialized" { return }
    if method == "initialize" {
        result(id, ["protocolVersion":"2024-11-05","capabilities":["tools":[:]],"serverInfo":["name":"luqengine-mcp","version":"0.1.0"]])
        return
    }
    if method == "ping" { result(id, [:]); return }
    if method == "tools/list" { result(id, ["tools":tools]); return }
    if method == "tools/call" {
        let params = message["params"] as? [String: Any] ?? [:]
        let name = params["name"] as? String ?? ""
        let args = params["arguments"] as? [String: Any] ?? [:]
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        switch name {
        case "create_scene":
            let raw = args["name"] as? String ?? "Main"
            let safe = raw.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "..", with: "-")
            let url = root.appendingPathComponent("\(safe).luqscene")
            let scene: [String: Any] = ["format":"luqscene","version":1,"name":safe,"objects":[["name":"Camera","type":"camera"],["name":"Key Light","type":"directional_light"],["name":"Cloth","type":"cloth","resolution":32,"wrinkleIntensity":0.65]]]
            do {
                let data = try JSONSerialization.data(withJSONObject: scene, options: [.prettyPrinted,.sortedKeys])
                try data.write(to: url, options: .atomic)
                result(id, textContent("Created \(url.lastPathComponent)"))
            } catch { result(id, textContent(error.localizedDescription, isError:true)) }
        case "create_cloth_config":
            let raw = args["name"] as? String ?? "Cloth"
            let safe = raw.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "..", with: "-")
            let resolution = max(4, min(256, args["resolution"] as? Int ?? 48))
            let stiffness = max(0.05, min(1.0, args["stiffness"] as? Double ?? 0.72))
            let config: [String: Any] = ["type":"cloth","name":safe,"resolution":resolution,"stiffness":stiffness,"wrinkleIntensity":0.8,"microFoldScale":18.0,"selfCollision":true,"windEnabled":true]
            do {
                let data = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted,.sortedKeys])
                try data.write(to: root.appendingPathComponent("\(safe).cloth.json"), options: .atomic)
                result(id, textContent("Created cloth configuration for \(safe)"))
            } catch { result(id, textContent(error.localizedDescription, isError:true)) }
        case "inspect_project":
            do {
                let names = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
                result(id, textContent(names.joined(separator:"\n")))
            } catch { result(id, textContent(error.localizedDescription, isError:true)) }
        default: error(id, -32602, "Unknown tool: \(name)")
        }
        return
    }
    if method == "resources/list" { result(id, ["resources":[]]); return }
    error(id, -32601, "Method not found: \(method)")
}

while let line = readLine() {
    guard let data = line.data(using: .utf8),
          let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
    handle(message)
}
