import Foundation
import MetalKit
import simd

final class Renderer: NSObject, MTKViewDelegate {
    private var pipeline: MTLRenderPipelineState?
    private var start = CACurrentMediaTime()
    private let vertices: [SIMD4<Float>] = [
        SIMD4(-1,-1, 1,1), SIMD4(1,-1, 1,1), SIMD4(1,1, 1,1),
        SIMD4(-1,-1, 1,1), SIMD4(1,1, 1,1), SIMD4(-1,1, 1,1)
    ]

    func configure(view: MTKView) {
        guard let device = view.device else { return }
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        struct Out { float4 position [[position]]; float2 uv; };
        vertex Out vertexMain(uint id [[vertex_id]], constant float &time [[buffer(0)]]) {
            float2 p[6] = {float2(-0.7,-0.6),float2(0.7,-0.6),float2(0.7,0.6),float2(-0.7,-0.6),float2(0.7,0.6),float2(-0.7,0.6)};
            float a = time * 0.35;
            float2 q = float2(p[id].x*cos(a)-p[id].y*sin(a), p[id].x*sin(a)+p[id].y*cos(a));
            Out o; o.position=float4(q,0,1); o.uv=p[id]*0.5+0.5; return o;
        }
        fragment float4 fragmentMain(Out in [[stage_in]]) {
            float glow = 0.5 + 0.5*sin(in.uv.x*18.0)*sin(in.uv.y*13.0);
            return float4(0.10+glow*0.08,0.48+glow*0.22,0.78+glow*0.18,1);
        }
        """
        do {
            let library = try device.makeLibrary(source: source, options: nil)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "vertexMain")
            descriptor.fragmentFunction = library.makeFunction(name: "fragmentMain")
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
            pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            NSLog("LuqEngine Metal pipeline error: %@", error.localizedDescription)
        }
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let pipeline, let buffer = view.device?.makeBuffer(bytes: vertices, length: MemoryLayout<SIMD4<Float>>.stride * vertices.count) else { return }
        guard let command = view.device?.makeCommandQueue()?.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        var time = Float(CACurrentMediaTime() - start)
        encoder.setVertexBytes(&time, length: MemoryLayout<Float>.size, index: 0)
        encoder.setVertexBuffer(buffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
}
