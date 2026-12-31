import AppKit
import CryptoKit
import SwiftUI
import UniformTypeIdentifiers

private struct MarketplacePackage: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var description: String
    var author: String
    var version: String
    var kind: String
    var cid: String
    var sha256: String
    var publishedAt: String
}

struct MarketplaceView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiAddress = "http://127.0.0.1:5001"
    @State private var query = ""
    @State private var kind = "plugin"
    @State private var results: [MarketplacePackage] = []
    @State private var localPackages: [MarketplacePackage] = UserDefaults.standard.data(forKey: "LinoP2PPublishedPackages").flatMap { try? JSONDecoder().decode([MarketplacePackage].self, from: $0) } ?? []
    @State private var status = "Start IPFS (Kubo) locally. Lino discovers other publishers through the IPFS peer-to-peer network."
    @State private var busy = false
    @State private var showingUpload = false
    @State private var subscriptionTask: Task<Void, Never>?
    @State private var activeSearchID = ""

    private let topic = "lino-marketplace-v1"

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("Lino P2P Marketplace", systemImage: "point.3.connected.trianglepath.dotted").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }
            }
            HStack {
                TextField("Local IPFS API (127.0.0.1:5001)", text: $apiAddress)
                    .textFieldStyle(.roundedBorder)
                Button("Reconnect") { restartListener() }
            }
            HStack {
                Picker("Type", selection: $kind) {
                    Text("Plugins").tag("plugin")
                    Text("3D Assets").tag("asset")
                }.frame(width: 150)
                TextField("Search packages shared by online peers", text: $query)
                    .textFieldStyle(.roundedBorder)
                Button("Search") { Task { await searchPeers() } }.disabled(busy || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            HStack {
                Button("Publish ZIP to P2P…") { showingUpload = true }.disabled(busy)
                Spacer()
                Text("Published by this device: \(localPackages.count)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            if busy { ProgressView() }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(results) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.name).font(.headline)
                                Spacer()
                                Text(item.version).font(.caption).foregroundStyle(.secondary)
                                Button("Download") { Task { await download(item) } }
                            }
                            Text(item.description).font(.caption)
                            Text("\(item.kind) • by \(item.author) • \(item.id)")
                                .font(.caption2).foregroundStyle(.secondary)
                            Text("IPFS: \(item.cid.prefix(22))… • SHA-256 verified after download")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(11).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            Text(status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            Text("P2P note: search sees peers currently online or metadata cached by connected peers. A package needs at least one online peer with its IPFS content to download. Packages are publisher-shared, not centrally moderated.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 720, height: 590)
        .onAppear { restartListener() }
        .onDisappear { subscriptionTask?.cancel() }
        .fileImporter(isPresented: $showingUpload, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            Task { await publish(url) }
        }
    }

    private func apiBase() -> URL? {
        let value = apiAddress.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: value), url.scheme == "http",
              let host = url.host,
              ["127.0.0.1", "localhost", "::1"].contains(host) else { return nil }
        return url
    }

    private func rpcURL(_ command: String, args: [String]) -> URL? {
        guard let base = apiBase() else { return nil }
        var components = URLComponents(url: base.appendingPathComponent("api/v0/\(command)"), resolvingAgainstBaseURL: false)
        components?.queryItems = args.map { value in
            if value.hasPrefix("pin=") || value.hasPrefix("cid-version=") || value.hasPrefix("wrap-with-directory="), let separator = value.firstIndex(of: "=") {
                return URLQueryItem(name: String(value[..<separator]), value: String(value[value.index(after: separator)...]))
            }
            return URLQueryItem(name: "arg", value: value)
        }
        return components?.url
    }

    private func rpc(_ command: String, args: [String] = [], body: Data? = nil, contentType: String? = nil) async throws -> Data {
        guard let url = rpcURL(command, args: args) else { throw NSError(domain: "LinoP2P", code: 1, userInfo: [NSLocalizedDescriptionKey: "Use the local IPFS API at http://127.0.0.1:5001. Remote unauthenticated API endpoints are blocked."]) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "IPFS API request failed"
            throw NSError(domain: "LinoP2P", code: (response as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return data
    }

    @MainActor private func restartListener() {
        subscriptionTask?.cancel()
        subscriptionTask = Task { await listenForPeerMessages() }
    }

    @MainActor private func listenForPeerMessages() async {
        guard let url = rpcURL("pubsub/sub", args: [topic]) else {
            status = "Use the local Kubo API at http://127.0.0.1:5001."
            return
        }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        components.queryItems?.append(URLQueryItem(name: "discover", value: "true"))
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            status = "Connected to local IPFS node. Listening for Lino peers…"
            for try await line in bytes.lines {
                if Task.isCancelled { break }
                guard let data = line.data(using: .utf8),
                      let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let encoded = envelope["data"] as? String,
                      let messageData = Data(base64Encoded: encoded),
                      let message = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any] else { continue }
                await handlePeerMessage(message)
            }
        } catch {
            if !Task.isCancelled {
                status = "Cannot connect to IPFS pubsub. Install/start Kubo and enable pubsub: \(error.localizedDescription)"
            }
        }
    }

    @MainActor private func handlePeerMessage(_ message: [String: Any]) async {
        guard let type = message["type"] as? String else { return }
        if type == "announce", let raw = message["package"],
           let data = try? JSONSerialization.data(withJSONObject: raw),
           let item = try? JSONDecoder().decode(MarketplacePackage.self, from: data) {
            cache(item)
            return
        }
        if type == "search",
           let requestID = message["requestID"] as? String,
           let text = message["query"] as? String,
           let requestedKind = message["kind"] as? String {
            let matches = (localPackages + results).filter { $0.kind == requestedKind && searchable($0, query: text) }.uniqued()
            for item in matches { await sendPeerMessage(["type": "result", "requestID": requestID, "package": item.dictionary]) }
            return
        }
        if type == "result",
           let requestID = message["requestID"] as? String,
           requestID == activeSearchID,
           let raw = message["package"],
           let data = try? JSONSerialization.data(withJSONObject: raw),
           let item = try? JSONDecoder().decode(MarketplacePackage.self, from: data) {
            cache(item)
            if !results.contains(item) { results.append(item) }
        }
    }

    private func searchable(_ item: MarketplacePackage, query: String) -> Bool {
        [item.name, item.description, item.author, item.id].joined(separator: " ").localizedCaseInsensitiveContains(query)
    }

    private func cache(_ item: MarketplacePackage) {
        if !results.contains(item) && item.kind == kind { results.append(item) }
    }

    private func sendPeerMessage(_ object: [String: Any]) async {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let message = String(data: data, encoding: .utf8) else { return }
        do { _ = try await rpc("pubsub/pub", args: [topic, message]) }
        catch { status = "P2P message failed: \(error.localizedDescription)" }
    }

    @MainActor private func searchPeers() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        busy = true
        results = localPackages.filter { $0.kind == kind && searchable($0, query: term) }
        activeSearchID = UUID().uuidString
        await sendPeerMessage(["type": "search", "requestID": activeSearchID, "query": term, "kind": kind])
        try? await Task.sleep(for: .seconds(3))
        busy = false
        status = "Found \(results.count) matching packages from this device and peers that responded. Keep Lino and Kubo online to share."
    }

    private func manifest(from zip: URL, kind: String) throws -> [String: Any] {
        let name = kind == "plugin" ? "lino-plugin.json" : "lino-asset.json"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-p", zip.path, name]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let value = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "LinoP2P", code: 2, userInfo: [NSLocalizedDescriptionKey: "ZIP must contain a valid root \(name) manifest."])
        }
        return value
    }

    @MainActor private func publish(_ file: URL) async {
        guard file.startAccessingSecurityScopedResource() else { status = "Cannot access the selected ZIP."; return }
        defer { file.stopAccessingSecurityScopedResource() }
        busy = true
        defer { busy = false }
        do {
            let manifest = try manifest(from: file, kind: kind)
            guard let packageID = manifest["id"] as? String,
                  let name = manifest["name"] as? String,
                  let author = manifest["author"] as? String,
                  let description = manifest["description"] as? String else {
                throw NSError(domain: "LinoP2P", code: 3, userInfo: [NSLocalizedDescriptionKey: "Package manifest is missing id, name, author or description."])
            }
            let version = (kind == "plugin" ? manifest["pluginVersion"] : manifest["assetVersion"]) as? String ?? "0.0.0"
            let boundary = "LinoBoundary-\(UUID().uuidString)"
            var body = Data()
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(file.lastPathComponent)\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: application/zip\r\n\r\n".data(using: .utf8)!)
            body.append(try Data(contentsOf: file))
            body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
            let added = try await rpc("add", args: ["pin=true", "cid-version=1", "wrap-with-directory=false"], body: body, contentType: "multipart/form-data; boundary=\(boundary)")
            let lines = String(data: added, encoding: .utf8)?.split(separator: "\n") ?? []
            guard let last = lines.last, let json = try JSONSerialization.jsonObject(with: Data(last.utf8)) as? [String: Any],
                  let cid = json["Hash"] as? String else { throw URLError(.cannotParseResponse) }
            let fileData = try Data(contentsOf: file)
            let item = MarketplacePackage(id: packageID, name: name, description: description, author: author, version: version, kind: kind, cid: cid, sha256: SHA256.hash(data: fileData).map { String(format: "%02x", $0) }.joined(), publishedAt: ISO8601DateFormatter().string(from: Date()))
            if !localPackages.contains(item) { localPackages.append(item) }
            persistLocalPackages()
            await sendPeerMessage(["type": "announce", "package": item.dictionary])
            status = "Published to your IPFS node and announced to connected Lino peers. Keep this device online to seed the package."
        } catch { status = "Publish failed: \(error.localizedDescription)" }
    }

    @MainActor private func download(_ item: MarketplacePackage) async {
        busy = true
        defer { busy = false }
        do {
            let data = try await rpc("cat", args: [item.cid])
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard digest.caseInsensitiveCompare(item.sha256) == .orderedSame else {
                throw NSError(domain: "LinoP2P", code: 4, userInfo: [NSLocalizedDescriptionKey: "SHA-256 mismatch. The downloaded package was rejected."])
            }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "\(item.id.replacingOccurrences(of: "/", with: "-"))-\(item.version).zip"
            panel.allowedContentTypes = [.zip]
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            try data.write(to: destination, options: .atomic)
            status = "Downloaded and SHA-256 verified. This node now has the package bytes cached locally."
        } catch { status = "Download failed: \(error.localizedDescription). The publisher or another seeding peer may be offline." }
    }

    private func persistLocalPackages() {
        if let data = try? JSONEncoder().encode(localPackages) {
            UserDefaults.standard.set(data, forKey: "LinoP2PPublishedPackages")
        }
    }
}

private extension MarketplacePackage {
    var dictionary: [String: Any] {
        ["id": id, "name": name, "description": description, "author": author, "version": version, "kind": kind, "cid": cid, "sha256": sha256, "publishedAt": publishedAt]
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
