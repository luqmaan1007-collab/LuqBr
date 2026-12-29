import Foundation
import MetalKit
import simd

final class Renderer: NSObject, MTKViewDelegate {
    private var pipeline: MTLRenderPipelineState?
    private var depthState: MTLDepthStencilState?
    private var vertexBuffer: MTLBuffer?
    private let start = CACurrentMediaTime()

    private let vertices: [SIMD4<Float>] = [
        SIMD4(-1,-1, 1,1), SIMD4(1,-1, 1,1), SIMD4(1,1, 1,1), SIMD4(-1,-1, 1,1), SIMD4(1,1, 1,1), SIMD4(-1,1, 1,1),
        SIMD4(1,-1,-1,1), SIMD4(-1,-1,-1,1), SIMD4(-1,1,-1,1), SIMD4(1,-1,-1,1), SIMD4(-1,1,-1,1), SIMD4(1,1,-1,1),
        SIMD4(-1,-1,-1,1), SIMD4(-1,-1, 1,1), SIMD4(-1,1, 1,1), SIMD4(-1,-1,-1,1), SIMD4(-1,1, 1,1), SIMD4(-1,1,-1,1),
        SIMD4(1,-1, 1,1), SIMD4(1,-1,-1,1), SIMD4(1,1,-1,1), SIMD4(1,-1, 1,1), SIMD4(1,1,-1,1), SIMD4(1,1, 1,1),
        SIMD4(-1,1, 1,1), SIMD4(1,1, 1,1), SIMD4(1,1,-1,1), SIMD4(-1,1, 1,1), SIMD4(1,1,-1,1), SIMD4(-1,1,-1,1),
        SIMD4(-1,-1,-1,1), SIMD4(1,-1,-1,1), SIMD4(1,-1, 1,1), SIMD4(-1,-1,-1,1), SIMD4(1,-1, 1,1), SIMD4(-1,-1, 1,1)
    ]

    func configure(view: MTKView) {
        guard let device = view.device else { return }
        view.depthStencilPixelFormat = .depth32Float
        vertexBuffer = device.makeBuffer(bytes: vertices, length: MemoryLayout<SIMD4<Float>>.stride * vertices.count)
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        struct Out { float4 position [[position]]; float3 color; };
        vertex Out vertexMain(uint id [[vertex_id]], constant float &time [[buffer(0)]], constant float4 *points [[buffer(1)]]) {
            float3 p = points[id].xyz * 0.62;
            float ax = time * 0.42;
            float ay = time * 0.68;
            float3 rx = float3(p.x, p.y*cos(ax)-p.z*sin(ax), p.y*sin(ax)+p.z*cos(ax));
            float3 r = float3(rx.x*cos(ay)+rx.z*sin(ay), rx.y, -rx.x*sin(ay)+rx.z*cos(ay));
            float z = r.z + 3.2;
            Out o;
            o.position = float4(r.x * 1.7 / z, r.y * 1.7 / z, (z-1.0)/5.0, 1.0);
            o.color = 0.22 + 0.65 * (abs(points[id].xyz) * 0.5 + float3(0.1,0.25,0.45));
            return o;
        }
        fragment float4 fragmentMain(Out in [[stage_in]]) {
            return float4(in.color, 1.0);
        }
        """
        do {
            let library = try device.makeLibrary(source: source, options: nil)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "vertexMain")
            descriptor.fragmentFunction = library.makeFunction(name: "fragmentMain")
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
            descriptor.depthAttachmentPixelFormat = view.depthStencilPixelFormat
            pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
            let depth = MTLDepthStencilDescriptor()
            depth.depthCompareFunction = .less
            depth.isDepthWriteEnabled = true
            depthState = device.makeDepthStencilState(descriptor: depth)
        } catch {
            NSLog("LuqEngine Metal pipeline error: %@", error.localizedDescription)
        }
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let pipeline, let vertexBuffer,
              let command = view.device?.makeCommandQueue()?.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depthState)
        var time = Float(CACurrentMediaTime() - start)
        encoder.setVertexBytes(&time, length: MemoryLayout<Float>.size, index: 0)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count)
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
}
