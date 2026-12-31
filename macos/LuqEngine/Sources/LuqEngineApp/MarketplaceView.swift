import AppKit
import SwiftUI

private struct GitHubMarketplaceRepository: Decodable, Identifiable {
    let id: Int
    let fullName: String
    let htmlURL: URL
    let description: String?
    let defaultBranch: String
    let stargazersCount: Int
    let language: String?

    enum CodingKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case htmlURL = "html_url"
        case description
        case defaultBranch = "default_branch"
        case stargazersCount = "stargazers_count"
        case language
    }
}

private struct GitHubMarketplaceSearch: Decodable {
    let items: [GitHubMarketplaceRepository]
}

struct MarketplaceView: View {
    @Environment(\.dismiss) private var dismiss
    let projectURL: URL
    @State private var query = ""
    @State private var kind = "plugin"
    @State private var results: [GitHubMarketplaceRepository] = []
    @State private var status = "Search GitHub for Lino-compatible plugins and 3D asset repositories."
    @State private var busy = false
    @State private var downloaded = Set<Int>()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Lino Marketplace", systemImage: "shippingbox.fill").font(.title2.bold())
                    Text("Built-in GitHub discovery • no server address or IPFS setup")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
            }
            HStack(spacing: 10) {
                Picker("Category", selection: $kind) {
                    Text("Plugins").tag("plugin")
                    Text("3D Assets").tag("asset")
                }.frame(width: 125)
                TextField(kind == "plugin" ? "Search plugins, tools, gameplay systems…" : "Search characters, environments, props…", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await search() } }
                Button("Search") { Task { await search() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(busy)
            }
            HStack {
                Text("PROJECT DOWNLOAD LOCATION").font(.caption.bold()).foregroundStyle(.secondary)
                Spacer()
                Text("Assets/Marketplace/Downloads").font(.caption2).foregroundStyle(.secondary)
            }
            Divider()
            if busy {
                ProgressView("Searching GitHub…").frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(results) { item in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(item.fullName).font(.headline)
                                Spacer()
                                Label("\(item.stargazersCount)", systemImage: "star").font(.caption).foregroundStyle(.secondary)
                            }
                            Text(item.description?.isEmpty == false ? item.description! : "No repository description.")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(3)
                            HStack {
                                if let language = item.language {
                                    Text(language).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Link("View repository", destination: item.htmlURL)
                                Button(downloaded.contains(item.id) ? "Downloaded" : "Download ZIP") {
                                    Task { await download(item) }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(busy || downloaded.contains(item.id))
                            }
                        }
                        .padding(12)
                        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
                    }
                    if !busy && results.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "shippingbox")
                                .font(.system(size: 30))
                                .foregroundStyle(.secondary)
                            Text("No results yet")
                                .font(.headline)
                            Text("Search GitHub for community repositories. Only projects with a compatible Lino manifest or asset package can be imported into the engine.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 420)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 28)
                    }
                }
            }
            Text(status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            Text("Downloads are saved as ZIP files and are not executed automatically. Review the repository, licence and package contents before importing or running third-party code. GitHub discovery is public; publishing and moderation require a separate marketplace service.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(minWidth: 720, idealWidth: 780, minHeight: 560, idealHeight: 620)
        .task { await search() }
    }

    @MainActor private func search() async {
        busy = true
        defer { busy = false }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = kind == "plugin" ? "game engine plugin extension" : "free 3D game assets glTF GLB models"
        let searchText = term.isEmpty ? category : category + " " + term
        var components = URLComponents(string: "https://api.github.com/search/repositories")!
        components.queryItems = [
            URLQueryItem(name: "q", value: searchText),
            URLQueryItem(name: "sort", value: "stars"),
            URLQueryItem(name: "order", value: "desc"),
            URLQueryItem(name: "per_page", value: "30")
        ]
        guard let url = components.url else { status = "Could not create GitHub search request."; return }
        var request = URLRequest(url: url)
        request.setValue("Lino-Game-Engine", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw NSError(domain: "LinoMarketplace", code: (response as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: "GitHub search request failed. Check your internet connection or GitHub rate limit."])
            }
            let decoder = JSONDecoder()
            results = try decoder.decode(GitHubMarketplaceSearch.self, from: data).items
            status = "Found \(results.count) public GitHub repositories. Search results are community projects, not pre-approved Lino packages."
        } catch {
            results = []
            status = "Marketplace search failed: \(error.localizedDescription)"
        }
    }

    @MainActor private func download(_ item: GitHubMarketplaceRepository) async {
        busy = true
        defer { busy = false }
        let archiveURL = URL(string: "https://api.github.com/repos/\(item.fullName)/zipball/\(item.defaultBranch.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? item.defaultBranch)")!
        var request = URLRequest(url: archiveURL)
        request.setValue("Lino-Game-Engine", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
                throw NSError(domain: "LinoMarketplace", code: (response as? HTTPURLResponse)?.statusCode ?? -1, userInfo: [NSLocalizedDescriptionKey: "GitHub did not return a repository archive."])
            }
            let folder = projectURL.appendingPathComponent("Assets/Marketplace/Downloads", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let safeName = item.fullName.replacingOccurrences(of: "/", with: "-")
            let destination = folder.appendingPathComponent(safeName + ".zip")
            try data.write(to: destination, options: .atomic)
            downloaded.insert(item.id)
            status = "Downloaded \(item.fullName) to \(destination.path). Review it before importing."
        } catch {
            status = "Download failed: \(error.localizedDescription)"
        }
    }
}
