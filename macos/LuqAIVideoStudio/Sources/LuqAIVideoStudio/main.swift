import SwiftUI
import AVKit
import AVFoundation
import Speech
import AppKit
import UniformTypeIdentifiers

struct EditClip: Identifiable {
    let id = UUID()
    let url: URL
    let duration: Double
    var start: Double = 0
    var end: Double
    var title: String { url.deletingPathExtension().lastPathComponent }
    var selectedDuration: Double { max(0.1, end - start) }
}

@MainActor
final class EditorModel: ObservableObject {
    @Published var clips: [EditClip] = []
    @Published var selectedID: UUID?
    @Published var status = "Ready"
    @Published var isExporting = false
    @Published var transcript = ""
    @Published var subtitleLines: [String] = []
    @Published var player = AVPlayer()
    @Published var projectName = "Untitled Project"

    var selectedIndex: Int? { clips.firstIndex { $0.id == selectedID } }
    var selectedClip: EditClip? { selectedIndex.map { clips[$0] } }
    var totalDuration: Double { clips.reduce(0) { $0 + $1.selectedDuration } }

    func importMedia() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .audio, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            let asset = AVURLAsset(url: url)
            let duration = CMTimeGetSeconds(asset.duration)
            guard duration.isFinite, duration > 0 else { continue }
            clips.append(EditClip(url: url, duration: duration, end: duration))
        }
        if selectedID == nil { selectedID = clips.first?.id }
        loadPreview()
        status = "Imported \(panel.urls.count) media file(s)"
    }

    func loadPreview() {
        guard let clip = selectedClip else { player.replaceCurrentItem(with: nil); return }
        player.replaceCurrentItem(with: AVPlayerItem(url: clip.url))
        player.seek(to: CMTime(seconds: clip.start, preferredTimescale: 600))
    }

    func updateTrim(start: Double? = nil, end: Double? = nil) {
        guard let index = selectedIndex else { return }
        if let start { clips[index].start = min(max(0, start), max(0, clips[index].end - 0.1)) }
        if let end { clips[index].end = max(min(clips[index].duration, end), clips[index].start + 0.1) }
        loadPreview()
    }

    func removeSelected() {
        guard let index = selectedIndex else { return }
        clips.remove(at: index)
        selectedID = clips.indices.contains(index) ? clips[index].id : clips.last?.id
        loadPreview()
        status = "Clip removed"
    }

    func transcribeSelected() {
        guard let clip = selectedClip else { status = "Import and select a video first"; return }
        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else {
            status = "Speech recognition is unavailable on this Mac"
            return
        }
        SFSpeechRecognizer.requestAuthorization { authorization in
            DispatchQueue.main.async {
                guard authorization == .authorized else { self.status = "Speech recognition permission denied"; return }
                let request = SFSpeechURLRecognitionRequest(url: clip.url)
                request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
                request.shouldReportPartialResults = true
                self.status = request.requiresOnDeviceRecognition ? "Transcribing locally…" : "Transcribing…"
                recognizer.recognitionTask(with: request) { result, error in
                    DispatchQueue.main.async {
                        if let result {
                            self.transcript = result.bestTranscription.formattedString
                            self.subtitleLines = result.bestTranscription.segments.map { segment in
                                let start = self.srtTime(segment.timestamp)
                                let end = self.srtTime(segment.timestamp + segment.duration)
                                return "\(start) --> \(end)\n\(segment.substring)"
                            }
                            if result.isFinal { self.status = "Transcription complete" }
                        }
                        if let error { self.status = "Transcription: \(error.localizedDescription)" }
                    }
                }
            }
        }
    }

    func srtTime(_ seconds: Double) -> String {
        let ms = max(0, Int(seconds * 1000))
        let h = ms / 3_600_000
        let m = (ms / 60_000) % 60
        let s = (ms / 1000) % 60
        let milli = ms % 1000
        return String(format: "%02d:%02d:%02d,%03d", h, m, s, milli)
    }

    func saveSubtitles() {
        guard !subtitleLines.isEmpty else { status = "Transcribe a clip first"; return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Subtitles.srt"
        panel.allowedContentTypes = [.init(filenameExtension: "srt")!]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let body = subtitleLines.enumerated().map { "\($0.offset + 1)\n\($0.element)" }.joined(separator: "\n\n")
        do { try body.write(to: url, atomically: true, encoding: .utf8); status = "Subtitles saved" }
        catch { status = error.localizedDescription }
    }

    func exportMovie() {
        guard !clips.isEmpty else { status = "Import media before exporting"; return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(projectName).mp4"
        panel.allowedContentTypes = [.mpeg4Movie]
        guard panel.runModal() == .OK, let outputURL = panel.url else { return }
        isExporting = true
        status = "Preparing export…"
        Task {
            do {
                let composition = AVMutableComposition()
                guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    throw NSError(domain: "LuqAI", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create video track"])
                }
                let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
                var cursor = CMTime.zero
                for clip in clips {
                    let asset = AVURLAsset(url: clip.url)
                    let range = CMTimeRange(start: CMTime(seconds: clip.start, preferredTimescale: 600),
                                            duration: CMTime(seconds: clip.selectedDuration, preferredTimescale: 600))
                    if let sourceVideo = try await asset.loadTracks(withMediaType: .video).first {
                        try videoTrack.insertTimeRange(range, of: sourceVideo, at: cursor)
                    }
                    if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first {
                        try audioTrack?.insertTimeRange(range, of: sourceAudio, at: cursor)
                    }
                    cursor = CMTimeAdd(cursor, range.duration)
                }
                let preset = AVAssetExportPresetHighestQuality
                guard let exporter = AVAssetExportSession(asset: composition, presetName: preset) else {
                    throw NSError(domain: "LuqAI", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not create exporter"])
                }
                exporter.outputURL = outputURL
                exporter.outputFileType = .mp4
                exporter.shouldOptimizeForNetworkUse = true
                await withCheckedContinuation { continuation in
                    exporter.exportAsynchronously { continuation.resume() }
                }
                if let error = exporter.error { throw error }
                if exporter.status != .completed {
                    throw NSError(domain: "LuqAI", code: 3, userInfo: [NSLocalizedDescriptionKey: "Export failed: \(exporter.status.rawValue)"])
                }
                status = "Export complete: \(outputURL.lastPathComponent)"
            } catch {
                status = "Export failed: \(error.localizedDescription)"
            }
            isExporting = false
        }
    }
}

struct PlayerSurface: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .floating
        view.videoGravity = .resizeAspect
        return view
    }
    func updateNSView(_ view: AVPlayerView, context: Context) { view.player = player }
}

struct ContentView: View {
    @StateObject private var model = EditorModel()
    @State private var showAssistant = false
    @State private var showMarketplace = false

    var body: some View {
        VStack(spacing: 0) {
            header
            HStack(spacing: 0) {
                mediaPanel
                    .frame(width: 245)
                Divider()
                VStack(spacing: 0) {
                    preview
                    Divider()
                    timeline
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                inspector
                    .frame(width: 270)
            }
            statusBar
        }
        .frame(minWidth: 1120, minHeight: 720)
        .preferredColorScheme(.dark)
        .background(Color(red: 0.055, green: 0.065, blue: 0.085))
        .sheet(isPresented: $showAssistant) { LocalAssistantView(editor: model) }
        .sheet(isPresented: $showMarketplace) { FootageMarketplaceView(editor: model) }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "film.stack.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(.cyan)
            Text("LuqAI").font(.system(size: 20, weight: .bold))
            Text("VIDEO STUDIO").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(.secondary)
            Divider().frame(height: 24)
            TextField("Project name", text: $model.projectName).textFieldStyle(.plain).frame(maxWidth: 220)
            Spacer()
            Button(action: model.importMedia) { Label("Import", systemImage: "plus") }.keyboardShortcut("i", modifiers: [.command])
            Button { showAssistant = true } label: { Label("AI Assistant", systemImage: "brain.head.profile") }
            Button { showMarketplace = true } label: { Label("Marketplace", systemImage: "sparkles.rectangle.stack") }
            Button(action: model.exportMovie) { Label("Export MP4", systemImage: "square.and.arrow.up") }.buttonStyle(.borderedProminent).tint(.cyan).disabled(model.isExporting || model.clips.isEmpty)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(Color.white.opacity(0.045))
    }

    private var mediaPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MEDIA").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
                Spacer()
                Button(action: model.importMedia) { Image(systemName: "plus") }.buttonStyle(.plain)
            }
            if model.clips.isEmpty {
                ContentUnavailableView("No media", systemImage: "film", description: Text("Import video or audio to start editing"))
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(model.clips) { clip in
                            Button {
                                model.selectedID = clip.id
                                model.loadPreview()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "film").font(.title2).foregroundStyle(.cyan)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(clip.title).lineLimit(1).font(.system(size: 12, weight: .medium))
                                        Text(time(clip.duration)).font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if model.selectedID == clip.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.cyan) }
                                }
                                .padding(9)
                                .background(model.selectedID == clip.id ? Color.cyan.opacity(0.13) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
            Spacer()
            Text("LOCAL MEDIA").font(.system(size: 9, weight: .bold)).tracking(1.4).foregroundStyle(.tertiary)
        }
        .padding(14)
    }

    private var preview: some View {
        VStack(spacing: 10) {
            HStack {
                Text("PREVIEW").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
                Spacer()
                Button { model.player.seek(to: .zero); model.player.play() } label: { Label("Play", systemImage: "play.fill") }
                Button { model.player.pause() } label: { Image(systemName: "pause.fill") }
            }
            .padding(.horizontal, 16).padding(.top, 12)
            ZStack {
                Color.black
                if model.selectedClip != nil { PlayerSurface(player: model.player) }
                else { ContentUnavailableView("Preview", systemImage: "play.rectangle", description: Text("Select a clip from your media library")) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 16).padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity)
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TIMELINE").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
                Spacer()
                Text("\(model.clips.count) clips  ·  \(time(model.totalDuration))").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                if model.selectedClip != nil {
                    Button(role: .destructive, action: model.removeSelected) { Image(systemName: "trash") }.buttonStyle(.plain)
                }
            }
            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(model.clips) { clip in
                        Button {
                            model.selectedID = clip.id
                            model.loadPreview()
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Image(systemName: "waveform")
                                    Text(clip.title).lineLimit(1)
                                }.font(.system(size: 10, weight: .medium))
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 3).fill(Color.cyan.opacity(0.18))
                                        RoundedRectangle(cornerRadius: 3).fill(Color.cyan.opacity(0.65)).frame(width: max(8, geo.size.width * clip.selectedDuration / max(clip.duration, 0.1)))
                                    }
                                }.frame(height: 7)
                                Text("\(time(clip.start)) – \(time(clip.end))").font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
                            }
                            .padding(9).frame(width: max(140, min(260, clip.selectedDuration * 12)), height: 66, alignment: .leading)
                            .background(model.selectedID == clip.id ? Color.cyan.opacity(0.16) : Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(model.selectedID == clip.id ? Color.cyan : Color.white.opacity(0.08), lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                }
            }
            .frame(height: 78)
            Text("Select a clip to trim it in the inspector. Export joins clips in timeline order.")
                .font(.system(size: 10)).foregroundStyle(.tertiary)
        }
        .padding(14).frame(height: 155)
        .background(Color.white.opacity(0.025))
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("INSPECTOR").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
            if let clip = model.selectedClip {
                Text(clip.title).font(.system(size: 13, weight: .semibold)).lineLimit(2)
                Group {
                    HStack { Text("Trim start"); Spacer(); Text(time(clip.start)).monospacedDigit().foregroundStyle(.cyan) }
                    Slider(value: Binding(get: { model.selectedClip?.start ?? 0 }, set: { model.updateTrim(start: $0) }), in: 0...max(0.1, clip.end - 0.1))
                    HStack { Text("Trim end"); Spacer(); Text(time(clip.end)).monospacedDigit().foregroundStyle(.cyan) }
                    Slider(value: Binding(get: { model.selectedClip?.end ?? clip.duration }, set: { model.updateTrim(end: $0) }), in: min(clip.duration, clip.start + 0.1)...max(clip.duration, clip.start + 0.1))
                    HStack { Text("Duration"); Spacer(); Text(time(clip.selectedDuration)).foregroundStyle(.secondary) }
                }.font(.system(size: 11))
                Divider()
                Text("LOCAL AI").font(.caption.bold()).tracking(1.2).foregroundStyle(.secondary)
                Button(action: model.transcribeSelected) {
                    Label("Generate subtitles", systemImage: "captions.bubble").frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent).tint(.purple)
                Button(action: model.saveSubtitles) {
                    Label("Export SRT", systemImage: "text.alignleft").frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)
                if !model.transcript.isEmpty {
                    ScrollView {
                        Text(model.transcript).font(.system(size: 11)).frame(maxWidth: .infinity, alignment: .leading)
                    }.frame(maxHeight: 180)
                }
                Text("Speech recognition uses Apple's on-device engine when supported by macOS and the selected language.")
                    .font(.system(size: 10)).foregroundStyle(.tertiary)
            } else {
                ContentUnavailableView("Nothing selected", systemImage: "slider.horizontal.3", description: Text("Choose a clip to edit its settings"))
            }
            Spacer()
        }
        .padding(14)
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Circle().fill(model.isExporting ? .orange : .green).frame(width: 6, height: 6)
            Text(model.status).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Text("OFFLINE-FIRST  ·  NO AI API").font(.system(size: 9, weight: .bold)).tracking(1.2).foregroundStyle(.cyan.opacity(0.8))
        }.padding(.horizontal, 14).padding(.vertical, 8).background(Color.black.opacity(0.25))
    }

    private func time(_ seconds: Double) -> String {
        let value = max(0, Int(seconds))
        return String(format: "%02d:%02d", value / 60, value % 60)
    }
}

@main
struct LuqAIVideoStudioApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
