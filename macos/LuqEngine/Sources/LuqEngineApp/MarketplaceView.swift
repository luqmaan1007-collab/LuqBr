import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MarketplaceView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var endpoint = ProcessInfo.processInfo.environment["LINO_MARKETPLACE_URL"] ?? ""
    @State private var publisherToken = ""
    @State private var query = ""
    @State private var kind = "plugin"
    @State private var results: [[String: Any]] = []
    @State private var status = "Connect to your deployed Lino Marketplace HTTPS endpoint to search or publish packages."
    @State private var busy = false
    @State private var showingUpload = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Lino Marketplace", systemImage: "shippingbox").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }
            }
            TextField("Marketplace HTTPS URL", text: $endpoint)
                .textFieldStyle(.roundedBorder)
            HStack {
                Picker("Type", selection: $kind) {
                    Text("Plugins").tag("plugin")
                    Text("3D Assets").tag("asset")
                }.frame(width: 170)
                TextField("Search published packages", text: $query)
                    .textFieldStyle(.roundedBorder)
                Button("Search") { Task { await search() } }.disabled(busy || endpoint.isEmpty)
            }
            HStack {
                SecureField("Publisher token (for publishing)", text: $publisherToken)
                    .textFieldStyle(.roundedBorder)
                Button("Publish ZIP…") { showingUpload = true }
                    .disabled(busy || endpoint.isEmpty || publisherToken.isEmpty)
            }
            Divider()
            if busy { ProgressView() }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(results.enumerated()), id: \.offset) { entry in
                        let item = entry.element
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item["name"] as? String ?? "Unnamed package").font(.headline)
                                Spacer()
                                Text(item["version"] as? String ?? "").font(.caption).foregroundStyle(.secondary)
                                Button("Download") { Task { await download(item) } }
                            }
                            Text(item["description"] as? String ?? "").font(.caption)
                            Text("\(item["kind"] as? String ?? kind) • by \(item["author"] as? String ?? "Unknown") • \(item["id"] as? String ?? "")")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(11).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            Text(status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
        .padding(20)
        .frame(width: 680, height: 560)
        .fileImporter(isPresented: $showingUpload, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            Task { await publish(url) }
        }
    }

    private func baseURL() -> URL? {
        let value = endpoint.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: value), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    @MainActor private func search() async {
        guard let base = baseURL() else { status = "Enter a valid HTTPS marketplace URL. The marketplace server must be deployed first."; return }
        busy = true
        defer { busy = false }
        var components = URLComponents(url: base.appendingPathComponent("v1/search"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "q", value: query), URLQueryItem(name: "kind", value: kind)]
        do {
            let (data, response) = try await URLSession.shared.data(from: components.url!)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            results = payload?["items"] as? [[String: Any]] ?? []
            status = "Showing \(results.count) globally published packages. Pending submissions are never included."
        } catch { status = "Marketplace search failed: \(error.localizedDescription)" }
    }

    @MainActor private func download(_ item: [String: Any]) async {
        guard let base = baseURL(), let id = item["id"] as? String,
              let url = URL(string: "v1/packages/\(id)", relativeTo: base) else { status = "Invalid package download URL."; return }
        busy = true
        defer { busy = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = (id as NSString).lastPathComponent + ".zip"
            panel.allowedContentTypes = [.zip]
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            try data.write(to: destination, options: .atomic)
            status = "Downloaded \(id) to \(destination.path)"
        } catch { status = "Download failed: \(error.localizedDescription)" }
    }

    @MainActor private func publish(_ file: URL) async {
        guard let base = baseURL() else { status = "Enter a valid HTTPS marketplace URL."; return }
        guard file.startAccessingSecurityScopedResource() else { status = "Cannot access the selected ZIP."; return }
        defer { file.stopAccessingSecurityScopedResource() }
        busy = true
        defer { busy = false }
        do {
            var components = URLComponents(url: base.appendingPathComponent("v1/publish"), resolvingAgainstBaseURL: false)!
            components.queryItems = [URLQueryItem(name: "kind", value: kind)]
            var request = URLRequest(url: components.url!)
            request.httpMethod = "POST"
            request.setValue("Bearer \(publisherToken)", forHTTPHeaderField: "Authorization")
            request.setValue("application/zip", forHTTPHeaderField: "Content-Type")
            request.httpBody = try Data(contentsOf: file)
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            guard code == 202 else { throw NSError(domain: "LinoMarketplace", code: code, userInfo: [NSLocalizedDescriptionKey: payload?["error"] as? String ?? "Upload rejected"]) }
            status = "Submitted for moderation. It will appear in public search only after approval."
        } catch { status = "Publishing failed: \(error.localizedDescription)" }
    }
}
