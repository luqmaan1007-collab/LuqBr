import SwiftUI
import AppKit

@main
struct StorageSentinelApp: App {
    var body: some Scene {
        WindowGroup {
            DashboardView()
                .frame(minWidth: 760, minHeight: 620)
        }
        .windowStyle(.titleBar)
    }
}

struct VolumeReport {
    let total: Int64
    let available: Int64
    let importantAvailable: Int64?
    var used: Int64 { max(0, total - available) }
}

struct AppUsage: Identifiable {
    let id = UUID()
    let name: String
    let path: URL
    let bytes: Int64
}

@MainActor
final class StorageModel: ObservableObject {
    @Published var volume: VolumeReport?
    @Published var apps: [AppUsage] = []
    @Published var trashItems: [String] = []
    @Published var status = "Ready to inspect this Mac."
    @Published var isScanning = false

    func scan() {
        guard !isScanning else { return }
        isScanning = true
        status = "Reading disk and app metadata…"
        Task.detached(priority: .userInitiated) {
            let report = Self.readVolume()
            let appList = Self.readApps()
            let trash = Self.readTrash()
            await MainActor.run {
                self.volume = report
                self.apps = appList.sorted { $0.bytes > $1.bytes }
                self.trashItems = trash
                self.status = "Scan complete. No files were changed."
                self.isScanning = false
            }
        }
    }

    nonisolated private static func readVolume() -> VolumeReport? {
        let url = URL(fileURLWithPath: "/")
        guard let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityKey
        ]), let total = values.volumeTotalCapacity,
           let available = values.volumeAvailableCapacity else { return nil }
        let important = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
        return VolumeReport(total: Int64(total), available: Int64(available),
                            importantAvailable: important.map { Int64($0) })
    }

    nonisolated private static func readApps() -> [AppUsage] {
        let fm = FileManager.default
        let roots = [URL(fileURLWithPath: "/Applications", isDirectory: true),
                     fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)]
        var results: [AppUsage] = []
        for root in roots {
            guard let urls = try? fm.contentsOfDirectory(at: root,
                includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { continue }
            for url in urls where url.pathExtension == "app" {
                let size = directorySize(url)
                results.append(AppUsage(name: url.deletingPathExtension().lastPathComponent,
                                         path: url, bytes: size))
            }
        }
        return results
    }

    nonisolated private static func directorySize(_ url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return 0 }
        var total: Int64 = 0
        while let file = enumerator.nextObject() as? URL {
            if let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               values.isRegularFile == true, let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    nonisolated private static func readTrash() -> [String] {
        let trash = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        return (try? FileManager.default.contentsOfDirectory(atPath: trash.path)) ?? []
    }

    func openTrash() {
        NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"))
    }

    func openStorageSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
            NSWorkspace.shared.open(url)
        }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}

struct DashboardView: View {
    @StateObject private var model = StorageModel()
    private var formatter: ByteCountFormatter {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if let disk = model.volume {
                        diskCard(disk)
                    } else {
                        ContentUnavailableView("Storage not scanned", systemImage: "internaldrive",
                                               description: Text("Run a read-only scan to inspect the startup volume."))
                    }
                    appCard
                    trashCard
                    safetyNote
                }
                .padding(28)
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { model.scan() } label: {
                        Label("Scan Mac", systemImage: "arrow.clockwise")
                    }.disabled(model.isScanning)
                }
            }
        }
        .onAppear { model.scan() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "externaldrive.badge.checkmark").font(.system(size: 30))
                    .foregroundStyle(.tint)
                Text("Storage Sentinel").font(.largeTitle.bold())
            }
            Text("A read-only health check for your Apple Silicon Mac.")
                .foregroundStyle(.secondary)
            Text(model.status).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func diskCard(_ disk: VolumeReport) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    metric("Available now", formatter.string(fromByteCount: disk.available))
                    Spacer()
                    metric("Total capacity", formatter.string(fromByteCount: disk.total))
                }
                ProgressView(value: Double(disk.used), total: Double(max(1, disk.total)))
                HStack {
                    Text("Used: \(formatter.string(fromByteCount: disk.used))")
                    Spacer()
                    Text("Free: \(formatter.string(fromByteCount: disk.available))")
                }.font(.caption).foregroundStyle(.secondary)
                if let important = disk.importantAvailable {
                    Text("macOS important-usage estimate: \(formatter.string(fromByteCount: important))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("Finder may show a different figure because APFS snapshots, purgeable space, local backups and system data do not map neatly to the sum of installed apps.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Open macOS Storage Settings", action: model.openStorageSettings)
            }.padding(.vertical, 6)
        } label: { Label("Startup disk", systemImage: "internaldrive") }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).monospacedDigit()
        }
    }

    private var appCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("Installed apps in /Applications and ~/Applications")
                    .font(.caption).foregroundStyle(.secondary)
                if model.apps.isEmpty {
                    Text("No app bundles found, or access was restricted.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.apps.prefix(12)) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name)
                                Text(app.path.path).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                            }
                            Spacer()
                            Text(formatter.string(fromByteCount: app.bytes))
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                        if app.id != model.apps.prefix(12).last?.id { Divider() }
                    }
                    Text("Showing up to 12 largest apps. App bundle sizes exclude shared support files and data stored elsewhere.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.vertical, 6)
        } label: { Label("App size audit", systemImage: "square.grid.2x2") }
    }

    private var trashCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Label("\(model.trashItems.count) item(s) visible in your user Trash",
                      systemImage: "trash").font(.headline)
                Text("If deleted items reappear, common causes include cloud sync, another mounted volume's separate Trash, an app restoring files, or a permissions/filesystem issue. This scan only checks your home-folder Trash; it does not inspect or alter other volumes.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button("Open Trash") { model.openTrash() }
                    Button("Check Full Disk Access") { model.openPrivacySettings() }
                }
                Text("Grant Full Disk Access only if you understand why it is needed. This app does not request it automatically.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(.vertical, 6)
        } label: { Label("Trash diagnostics", systemImage: "trash") }
    }

    private var safetyNote: some View {
        Label("Safety: this app never deletes, moves, empties, repairs or rewrites files. All scans are read-only.",
              systemImage: "lock.shield")
            .font(.callout).foregroundStyle(.green)
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}
