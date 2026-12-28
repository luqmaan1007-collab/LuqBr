import SwiftUI
import AVFoundation
import Vision
import UIKit

final class TechniqueCoachModel: NSObject, ObservableObject {
    @Published var instruction = "Position your full body in the camera frame."
    @Published var cameraReady = false
    @Published var personVisible = false
    @Published var poseQuality = "Waiting for camera"

    let session = AVCaptureSession()
    private let cameraQueue = DispatchQueue(label: "learny.pose.camera")
    private let output = AVCaptureVideoDataOutput()
    private var configured = false
    private var lastAnalysis = Date.distantPast
    private var isStopping = false

    func start() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard granted else {
            await MainActor.run {
                self.instruction = "Camera access is off. Enable it in Settings → Learny → Camera."
                self.poseQuality = "Camera permission required"
                self.cameraReady = false
            }
            return
        }
        await MainActor.run {
            self.instruction = "Starting camera…"
            self.poseQuality = "Preparing camera"
        }
        cameraQueue.async { [weak self] in
            self?.configureAndStart()
        }
    }

    private func configureAndStart() {
        guard !isStopping else { return }
        if configured {
            if !session.isRunning { session.startRunning() }
            let running = session.isRunning
            DispatchQueue.main.async {
                self.cameraReady = running
                self.poseQuality = running ? "Camera ready · analysing movement" : "Camera could not start"
            }
            return
        }

        session.beginConfiguration()
        session.sessionPreset = .high

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: .back
        )
        guard let camera = discovery.devices.first ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input) else {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.instruction = "No compatible camera was found on this device."
                self.poseQuality = "Camera unavailable"
                self.cameraReady = false
            }
            return
        }

        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: cameraQueue)

        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.instruction = "The camera could not start its video analysis. Close other camera apps and try again."
                self.poseQuality = "Video analysis unavailable"
                self.cameraReady = false
            }
            return
        }

        session.addOutput(output)
        session.commitConfiguration()
        configured = true
        session.startRunning()
        let running = session.isRunning
        DispatchQueue.main.async {
            self.cameraReady = running
            self.poseQuality = running ? "Camera ready · analysing movement" : "Camera could not start"
            if !running {
                self.instruction = "The camera did not start. Close other camera apps and try again."
            }
        }
    }

    func stop() {
        cameraQueue.async { [weak self] in
            guard let self else { return }
            self.isStopping = true
            if self.session.isRunning { self.session.stopRunning() }
            self.isStopping = false
            DispatchQueue.main.async {
                self.cameraReady = false
                self.poseQuality = "Camera stopped"
            }
        }
    }
}

extension TechniqueCoachModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(lastAnalysis) > 0.7 else { return }
        lastAnalysis = Date()

        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .right)
        do {
            try handler.perform([request])
            guard let body = request.results?.first else {
                DispatchQueue.main.async {
                    self.personVisible = false
                    self.poseQuality = "No body detected"
                    self.instruction = "Step back until your full body is visible, improve the lighting, and keep the camera steady."
                }
                return
            }

            let points = try body.recognizedPoints(.all)
            let visible = points.values.filter { $0.confidence > 0.35 }.count
            var nextInstruction = "Keep your shoulders and hands visible so the coach can check your guard."
            if visible < 6 {
                nextInstruction = "Move into the centre of the frame and make sure your arms and legs are visible."
            } else {
                let leftWrist = points[.leftWrist]
                let rightWrist = points[.rightWrist]
                let nose = points[.nose]
                let leftShoulder = points[.leftShoulder]
                let rightShoulder = points[.rightShoulder]

                if let nose, let leftWrist, let rightWrist,
                   nose.confidence > 0.35, leftWrist.confidence > 0.35, rightWrist.confidence > 0.35 {
                    let handAverage = (leftWrist.location.y + rightWrist.location.y) / 2
                    if handAverage < nose.location.y - 0.08 {
                        nextInstruction = "Bring both hands higher to protect your face. Keep your chin tucked."
                    } else {
                        nextInstruction = "Good guard visibility. Keep your chin tucked and move with control."
                    }
                }

                if let leftShoulder, let rightShoulder,
                   leftShoulder.confidence > 0.35, rightShoulder.confidence > 0.35 {
                    let shoulderWidth = abs(leftShoulder.location.x - rightShoulder.location.x)
                    if shoulderWidth < 0.10 {
                        nextInstruction = "Turn slightly sideways into your stance instead of facing the camera square-on."
                    }
                }
            }

            DispatchQueue.main.async {
                self.personVisible = visible >= 6
                self.poseQuality = "Tracking \(visible) body landmarks"
                self.instruction = nextInstruction
            }
        } catch {
            DispatchQueue.main.async {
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
                            .overlay {
                                VStack(spacing: 8) {
                                    Image(systemName: "camera.fill").font(.largeTitle)
                                    Text(coach.cameraReady ? "Camera is ready" : "Camera preview appears here")
                                }
                            }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label(coach.personVisible ? "Body detected" : coach.poseQuality,
                              systemImage: coach.personVisible ? "figure.stand" : "viewfinder")
                            .font(.headline)
                        Text(coach.instruction).font(.body)
                        Label("Apple Vision body-pose tracking", systemImage: "sensor")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))

                    Button(started ? "Stop camera" : "Enable camera and start") {
                        if started {
                            coach.stop()
                            started = false
                        } else {
                            started = true
                            Task { await coach.start() }
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(.red).frame(maxWidth: .infinity)

                    Text("Uses the standard device camera and Apple Vision. Keep your full body visible and stop if a movement causes pain.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding()
            }
        }
        .navigationTitle("Technique Coach")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            coach.stop()
            started = false
        }
    }
}
