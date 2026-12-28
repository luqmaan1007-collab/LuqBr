import SwiftUI
import AVFoundation
import Vision
import ARKit
import UIKit

@MainActor
final class TechniqueCoachModel: ObservableObject {
    @Published var instruction = "Position your full body in the camera frame."
    @Published var cameraReady = false
    @Published var personVisible = false
    @Published var lidarAvailable = false
    @Published var poseQuality = "Waiting for camera"
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "learny.pose.camera")
    private let output = AVCaptureVideoDataOutput()
    private var configured = false
    private var lastAnalysis = Date.distantPast

    func start() async {
        lidarAvailable = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) || ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard granted else { instruction = "Enable camera access in Settings → Learny → Camera."; return }
        queue.async { [weak self] in self?.configureAndStart() }
    }

    private func configureAndStart() {
        guard !configured else { if !session.isRunning { session.startRunning() }; return }
        session.beginConfiguration()
        session.sessionPreset = .high
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else {
            session.commitConfiguration()
            Task { @MainActor in instruction = "No compatible camera was found. Try another device camera." }
            return
        }
        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        configured = true
        session.startRunning()
        Task { @MainActor in cameraReady = true; poseQuality = "Camera ready · analysing movement" }
    }

    func stop() { queue.async { if self.session.isRunning { self.session.stopRunning() } } }
}

extension TechniqueCoachModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        Task { @MainActor [weak self] in
            guard let self, Date().timeIntervalSince(self.lastAnalysis) > 0.7 else { return }
            self.lastAnalysis = Date()
            let request = VNDetectHumanBodyPoseRequest()
            let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .right)
            do {
                try handler.perform([request])
                guard let body = request.results?.first else {
                    self.personVisible = false
                    self.poseQuality = "No body detected"
                    self.instruction = "Step back until your full body is visible, improve the lighting, and keep the camera steady."
                    return
                }
                let points = try body.recognizedPoints(.all)
                let visible = points.values.filter { $0.confidence > 0.35 }.count
                self.personVisible = visible >= 6
                self.poseQuality = "Tracking \(visible) body landmarks"
                guard visible >= 6 else {
                    self.instruction = "Move into the centre of the frame and make sure your arms and legs are visible."
                    return
                }
                let leftWrist = points[.leftWrist], rightWrist = points[.rightWrist]
                let leftShoulder = points[.leftShoulder], rightShoulder = points[.rightShoulder]
                let nose = points[.nose]
                if let nose, let leftWrist, let rightWrist,
                   nose.confidence > 0.35, leftWrist.confidence > 0.35, rightWrist.confidence > 0.35 {
                    let handAverage = (leftWrist.location.y + rightWrist.location.y) / 2
                    if handAverage < nose.location.y - 0.08 {
                        self.instruction = "Bring both hands higher to protect your face. Keep your chin tucked."
                        return
                    }
                }
                if let leftShoulder, let rightShoulder, leftShoulder.confidence > 0.35, rightShoulder.confidence > 0.35 {
                    let shoulderWidth = abs(leftShoulder.location.x - rightShoulder.location.x)
                    if shoulderWidth < 0.10 {
                        self.instruction = "Turn slightly sideways into your stance instead of facing the camera square-on."
                    } else {
                        self.instruction = "Good stance visibility. Keep your guard up, knees soft, and move with control."
                    }
                } else {
                    self.instruction = "Keep your shoulders and hands visible so the coach can check your guard."
                }
            } catch {
                self.instruction = "Pose tracking is unavailable in this frame. Adjust lighting and try again."
            }
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

struct TechniqueCoachScreen: View {
    @StateObject private var coach = TechniqueCoachModel()
    @State private var started = false
    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("AI Technique Coach").font(.largeTitle.bold())
                    Text("Camera-based pose feedback for stance and guard. This is a training aid, not a replacement for a qualified coach.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    if started && coach.cameraReady {
                        CameraPreview(session: coach.session)
                            .frame(height: 340)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        RoundedRectangle(cornerRadius: 20).fill(.black.opacity(0.08))
                            .frame(height: 220)
                            .overlay { VStack(spacing: 8) { Image(systemName: "camera.fill").font(.largeTitle); Text("Camera preview appears here") } }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Label(coach.personVisible ? "Body detected" : coach.poseQuality, systemImage: coach.personVisible ? "figure.stand" : "viewfinder")
                            .font(.headline)
                        Text(coach.instruction).font(.body)
                        Label(coach.lidarAvailable ? "LiDAR hardware detected · Vision tracking active" : "Camera + Vision pose tracking", systemImage: "sensor")
                            .font(.caption).foregroundStyle(.secondary)
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    Button(started ? "Stop camera" : "Enable camera and start") {
                        if started { coach.stop(); started = false }
                        else { started = true; Task { await coach.start() } }
                    }
                    .buttonStyle(.borderedProminent).tint(.red).frame(maxWidth: .infinity)
                    Text("Works with the standard iPhone camera using Apple Vision body-pose detection. LiDAR availability is detected; pose analysis currently uses Vision on all supported devices.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding()
            }
        }
        .navigationTitle("Technique Coach")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { coach.stop() }
    }
}
