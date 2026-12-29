import SwiftUI
import MetalKit

struct EditorView: View {
    @State private var selected = "Cloth"
    @State private var showInspector = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "cube.transparent").font(.title2).foregroundStyle(.cyan)
                Text("LuqEngine").font(.headline)
                Text("EARLY ACCESS").font(.caption2).padding(.horizontal, 7).padding(.vertical, 4)
                    .background(.cyan.opacity(0.14), in: Capsule()).foregroundStyle(.cyan)
                Spacer()
                Button { showInspector.toggle() } label: { Image(systemName: "sidebar.right") }
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16).padding(.vertical, 11)
            Divider()
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("SCENE").font(.caption.bold()).foregroundStyle(.secondary)
                    Label("Main Scene", systemImage: "square.3.layers.3d")
                    Label("Directional Light", systemImage: "sun.max")
                    Label("Demo Cube", systemImage: "cube")
                    Button { selected = "Cloth" } label: {
                        Label("Cloth Simulation", systemImage: "wind")
                    }.buttonStyle(.plain)
                    Spacer()
                    Text("ASSETS").font(.caption.bold()).foregroundStyle(.secondary)
                    Label("Materials", systemImage: "circle.lefthalf.filled")
                    Label("Meshes", systemImage: "triangle")
                }
                .padding(14).frame(width: 190, alignment: .leading)
                Divider()
                VStack(spacing: 0) {
                    HStack {
                        Text("Viewport").font(.caption.bold())
                        Spacer()
                        Text("Metal • Real-time").font(.caption2).foregroundStyle(.secondary)
                    }.padding(10)
                    MetalViewport().frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack {
                        Label("Perspective", systemImage: "view.3d")
                        Spacer()
                        Text("60 FPS target").foregroundStyle(.secondary)
                    }.font(.caption2).padding(9)
                }
                if showInspector {
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("INSPECTOR").font(.caption.bold()).foregroundStyle(.secondary)
                        Text(selected).font(.headline)
                        Text("Rendering").font(.subheadline.bold())
                        Toggle("Cast shadows", isOn: .constant(true))
                        Toggle("Receive shadows", isOn: .constant(true))
                        Divider()
                        Text("Cloth preview").font(.subheadline.bold())
                        Text("Procedural folds and wrinkle-ready material controls are part of the cloth pipeline. Full collision-grade simulation is an evolving module.")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                    }.padding(14).frame(width: 230, alignment: .leading)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(.dark)
    }
}

struct MetalViewport: NSViewRepresentable {
    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.035, green: 0.045, blue: 0.065, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        context.coordinator.configure(view: view)
        return view
    }
    func updateNSView(_ nsView: MTKView, context: Context) {}
    func makeCoordinator() -> Renderer { Renderer() }
}
