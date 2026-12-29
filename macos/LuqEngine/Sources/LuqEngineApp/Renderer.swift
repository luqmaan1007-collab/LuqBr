import Foundation
import MetalKit
import simd

private struct PBRVertex {
    var position: SIMD3<Float>
    var normal: SIMD3<Float>
}
private struct PBRUniforms {
    var modelViewProjection: simd_float4x4
    var model: simd_float4x4
    var normalMatrix: simd_float4x4
    var lightViewProjection: simd_float4x4
    var cameraPosition: SIMD4<Float>
    var lightDirection: SIMD4<Float>
    var lightColor: SIMD4<Float>
    var baseColor: SIMD4<Float>
    var material: SIMD4<Float>
}

final class Renderer: NSObject, MTKViewDelegate {
    private var pipeline: MTLRenderPipelineState?
    private var depthState: MTLDepthStencilState?
    private var vertexBuffer: MTLBuffer?
    private var commandQueue: MTLCommandQueue?
    private var shadowPipeline: MTLRenderPipelineState?
    private var shadowMap: MTLTexture?
    private var shadowSampler: MTLSamplerState?
    private let start = CACurrentMediaTime()
    private let vertexCount = 36
    private var vertices: [PBRVertex] = []

    override init() {
        let faces: [(SIMD3<Float>, [SIMD3<Float>])] = [
            (SIMD3(0,0,1),[SIMD3(-1,-1,1),SIMD3(1,-1,1),SIMD3(1,1,1),SIMD3(-1,-1,1),SIMD3(1,1,1),SIMD3(-1,1,1)]),
            (SIMD3(0,0,-1),[SIMD3(1,-1,-1),SIMD3(-1,-1,-1),SIMD3(-1,1,-1),SIMD3(1,-1,-1),SIMD3(-1,1,-1),SIMD3(1,1,-1)]),
            (SIMD3(-1,0,0),[SIMD3(-1,-1,-1),SIMD3(-1,-1,1),SIMD3(-1,1,1),SIMD3(-1,-1,-1),SIMD3(-1,1,1),SIMD3(-1,1,-1)]),
            (SIMD3(1,0,0),[SIMD3(1,-1,1),SIMD3(1,-1,-1),SIMD3(1,1,-1),SIMD3(1,-1,1),SIMD3(1,1,-1),SIMD3(1,1,1)]),
            (SIMD3(0,1,0),[SIMD3(-1,1,1),SIMD3(1,1,1),SIMD3(1,1,-1),SIMD3(-1,1,1),SIMD3(1,1,-1),SIMD3(-1,1,-1)]),
            (SIMD3(0,-1,0),[SIMD3(-1,-1,-1),SIMD3(1,-1,-1),SIMD3(1,-1,1),SIMD3(-1,-1,-1),SIMD3(1,-1,1),SIMD3(-1,-1,1)])
        ]
        vertices = faces.flatMap { face in face.1.map { PBRVertex(position:$0,normal:face.0) } }
        super.init()
    }

    func configure(view: MTKView) {
        guard let device=view.device else{return}
        commandQueue=device.makeCommandQueue()
        view.depthStencilPixelFormat = .depth32Float
        vertexBuffer=device.makeBuffer(bytes:vertices,length:MemoryLayout<PBRVertex>.stride*vertices.count,options:.storageModeShared)
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        struct VertexIn { float3 position [[attribute(0)]]; float3 normal [[attribute(1)]]; };
        struct Uniforms { float4x4 modelViewProjection; float4x4 model; float4x4 normalMatrix; float4x4 lightViewProjection; float4 cameraPosition; float4 lightDirection; float4 lightColor; float4 baseColor; float4 material; };
        struct VertexOut { float4 position [[position]]; float3 worldPosition; float3 normal; float4 shadowPosition; };
        vertex VertexOut pbrVertex(VertexIn in [[stage_in]],constant Uniforms& u [[buffer(1)]]) {
            VertexOut o; float4 world=u.model*float4(in.position,1.0); o.position=u.modelViewProjection*float4(in.position,1.0); o.worldPosition=world.xyz; o.normal=normalize((u.normalMatrix*float4(in.normal,0.0)).xyz); o.shadowPosition=u.lightViewProjection*world; return o;
        }
        vertex float4 shadowVertex(VertexIn in [[stage_in]],constant Uniforms& u [[buffer(1)]]) {
            return u.lightViewProjection*u.model*float4(in.position,1.0);
        }
        float distributionGGX(float3 N,float3 H,float roughness) {
            float a=roughness*roughness,a2=a*a,NdotH=max(dot(N,H),0.0),d=NdotH*NdotH*(a2-1.0)+1.0;
            return a2/max(0.0001,M_PI_F*d*d);
        }
        float geometrySchlickGGX(float NdotV,float roughness) {
            float r=roughness+1.0,k=(r*r)/8.0; return NdotV/max(0.0001,NdotV*(1.0-k)+k);
        }
        float3 fresnelSchlick(float c,float3 F0) { return F0+(1.0-F0)*pow(clamp(1.0-c,0.0,1.0),5.0); }
        float3 environmentSky(float3 d,float roughness) {
            float h=clamp(d.y*0.5+0.5,0.0,1.0);
            float3 sky=mix(float3(0.035,0.045,0.065),float3(0.20,0.34,0.52),h);
            float highlight=pow(max(d.y,0.0),mix(96.0,3.0,roughness));
            return sky+float3(0.8,0.9,1.0)*highlight*(1.0-roughness)*0.22;
        }
        fragment float4 pbrFragment(VertexOut in [[stage_in]],constant Uniforms& u [[buffer(0)]],depth2d<float> shadowTexture [[texture(0)]],sampler shadowSampler [[sampler(0)]]) {
            float3 N=normalize(in.normal),V=normalize(u.cameraPosition.xyz-in.worldPosition),L=normalize(-u.lightDirection.xyz),H=normalize(V+L);
            float metallic=clamp(u.material.x,0.0,1.0),roughness=clamp(u.material.y,0.045,1.0),ao=clamp(u.material.z,0.0,1.0);
            float3 albedo=max(u.baseColor.rgb,float3(0.0)),F0=mix(float3(0.04),albedo,metallic);
            float NDF=distributionGGX(N,H,roughness),G=geometrySchlickGGX(max(dot(N,V),0.0),roughness)*geometrySchlickGGX(max(dot(N,L),0.0),roughness);
            float3 F=fresnelSchlick(max(dot(H,V),0.0),F0),specular=(NDF*G*F)/max(0.0001,4.0*max(dot(N,V),0.0)*max(dot(N,L),0.0));
            float NdotL=max(dot(N,L),0.0); float3 kD=(1.0-F)*(1.0-metallic);
            float3 direct=(kD*albedo/M_PI_F+specular)*u.lightColor.rgb*u.lightColor.w*NdotL;
            float3 shadowNDC=in.shadowPosition.xyz/max(in.shadowPosition.w,0.0001);
            float2 shadowUV=shadowNDC.xy*float2(0.5,-0.5)+0.5;
            float shadow=1.0;
            if(all(shadowUV>=0.0)&&all(shadowUV<=1.0)&&shadowNDC.z>=0.0&&shadowNDC.z<=1.0) shadow=shadowTexture.sample_compare(shadowSampler,shadowUV,shadowNDC.z-0.0018);
            direct*=shadow;
            float3 reflection=environmentSky(reflect(-V,N),roughness)*F0*(1.0-roughness*0.55);
            float3 diffuse=environmentSky(N,1.0)*albedo*(1.0-metallic)*0.28;
            float3 color=(direct+reflection+diffuse)*ao;
            color=clamp((color*(2.51*color+0.03))/(color*(2.43*color+0.59)+0.14),0.0,1.0); color=pow(max(color,float3(0.0)),float3(1.0/2.2));
            return float4(color,u.baseColor.a);
        }
        """
        do {
            let library=try device.makeLibrary(source:source,options:nil)
            let descriptor=MTLRenderPipelineDescriptor()
            descriptor.vertexFunction=library.makeFunction(name:"pbrVertex")
            descriptor.fragmentFunction=library.makeFunction(name:"pbrFragment")
            let layout=MTLVertexDescriptor()
            layout.attributes[0].format = .float3; layout.attributes[0].offset=0; layout.attributes[0].bufferIndex=0
            layout.attributes[1].format = .float3; layout.attributes[1].offset=MemoryLayout<SIMD3<Float>>.stride; layout.attributes[1].bufferIndex=0
            layout.layouts[0].stride=MemoryLayout<PBRVertex>.stride
            descriptor.vertexDescriptor=layout
            descriptor.colorAttachments[0].pixelFormat=view.colorPixelFormat
            descriptor.depthAttachmentPixelFormat=view.depthStencilPixelFormat
            pipeline=try device.makeRenderPipelineState(descriptor:descriptor)
            let shadowDescriptor=MTLRenderPipelineDescriptor()
            shadowDescriptor.vertexFunction=library.makeFunction(name:"shadowVertex")
            shadowDescriptor.vertexDescriptor=layout
            shadowDescriptor.depthAttachmentPixelFormat = .depth32Float
            shadowDescriptor.colorAttachments[0].pixelFormat = .invalid
            shadowPipeline=try device.makeRenderPipelineState(descriptor:shadowDescriptor)
            let shadowTextureDescriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:1024,height:1024,mipmapped:false)
            shadowTextureDescriptor.usage=[.renderTarget,.shaderRead]
            shadowMap=device.makeTexture(descriptor:shadowTextureDescriptor)
            let samplerDescriptor=MTLSamplerDescriptor()
            samplerDescriptor.minFilter = .linear;samplerDescriptor.magFilter = .linear
            samplerDescriptor.sAddressMode = .clampToEdge;samplerDescriptor.tAddressMode = .clampToEdge
            samplerDescriptor.compareFunction = .lessEqual
            shadowSampler=device.makeSamplerState(descriptor:samplerDescriptor)
            let depth=MTLDepthStencilDescriptor();depth.depthCompareFunction = .less;depth.isDepthWriteEnabled=true
            depthState=device.makeDepthStencilState(descriptor:depth)
        } catch { NSLog("LuqEngine PBR pipeline error: %@",error.localizedDescription) }
    }
    private func perspective(_ aspect:Float)->simd_float4x4 {
        let y=1.0/tan(Float.pi/6),x=y/max(aspect,0.001),near:Float=0.1,far:Float=100,z=far/(near-far)
        return simd_float4x4(columns:(SIMD4(x,0,0,0),SIMD4(0,y,0,0),SIMD4(0,0,z,-1),SIMD4(0,0,z*near,0)))
    }
    private func lookAt(eye:SIMD3<Float>,center:SIMD3<Float>,up:SIMD3<Float>)->simd_float4x4 {
        let f=simd_normalize(center-eye),s=simd_normalize(simd_cross(f,up)),u=simd_cross(s,f)
        return simd_float4x4(columns:(SIMD4(s.x,u.x,-f.x,0),SIMD4(s.y,u.y,-f.y,0),SIMD4(s.z,u.z,-f.z,0),SIMD4(-simd_dot(s,eye),-simd_dot(u,eye),simd_dot(f,eye),1)))
    }
    private func orthographic(_ extent:Float,near:Float,far:Float)->simd_float4x4 {
        let z=1.0/(near-far)
        return simd_float4x4(columns:(SIMD4(1.0/extent,0,0,0),SIMD4(0,1.0/extent,0,0),SIMD4(0,0,z,0),SIMD4(0,0,near*z,1)))
    }
    private func translation(_ p:SIMD3<Float>)->simd_float4x4 {
        simd_float4x4(columns:(SIMD4(1,0,0,0),SIMD4(0,1,0,0),SIMD4(0,0,1,0),SIMD4(p.x,p.y,p.z,1)))
    }
    func draw(in view:MTKView) {
        guard let drawable=view.currentDrawable,let pass=view.currentRenderPassDescriptor,let pipeline,let vertexBuffer,let commandQueue,let command=commandQueue.makeCommandBuffer(),let encoder=command.makeRenderCommandEncoder(descriptor:pass) else{return}
        let t=Float(CACurrentMediaTime()-start),rotation=simd_quatf(angle:t*0.42,axis:SIMD3<Float>(0.35,1.0,0.18))
        let model=simd_float4x4(rotation),viewMatrix=translation(SIMD3<Float>(0,0,-4.2))
        let aspect=Float(max(view.drawableSize.width,1)/max(view.drawableSize.height,1)),projection=perspective(aspect)
        let lightView=lookAt(eye:SIMD3<Float>(4,6,3),center:SIMD3<Float>(0,0,0),up:SIMD3<Float>(0,1,0))
        let lightProjection=orthographic(4.5,near:0.1,far:20)
        let lightVP=lightProjection*lightView
        var u=PBRUniforms(modelViewProjection:projection*viewMatrix*model,model:model,normalMatrix:model.inverse.transpose,lightViewProjection:lightVP,cameraPosition:SIMD4(0,0,4.2,1),lightDirection:SIMD4(-0.45,-0.8,-0.35,0),lightColor:SIMD4(1.0,0.91,0.78,4.2),baseColor:SIMD4(0.16,0.48,0.82,1),material:SIMD4(0.72,0.28,1.0,0))
        if let shadowMap,let shadowPipeline,let shadowPass=makeShadowPass(texture:shadowMap),let shadowEncoder=command.makeRenderCommandEncoder(descriptor:shadowPass) {
            shadowEncoder.setRenderPipelineState(shadowPipeline)
            shadowEncoder.setDepthStencilState(depthState)
            shadowEncoder.setVertexBuffer(vertexBuffer,offset:0,index:0)
            shadowEncoder.setVertexBytes(&u,length:MemoryLayout<PBRUniforms>.stride,index:1)
            shadowEncoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:vertexCount)
            shadowEncoder.endEncoding()
        }
        encoder.setRenderPipelineState(pipeline);encoder.setDepthStencilState(depthState)
        if let shadowMap,let shadowSampler { encoder.setFragmentTexture(shadowMap,index:0);encoder.setFragmentSamplerState(shadowSampler,index:0) }
        encoder.setVertexBuffer(vertexBuffer,offset:0,index:0)
        encoder.setVertexBytes(&u,length:MemoryLayout<PBRUniforms>.stride,index:1)
        encoder.setFragmentBytes(&u,length:MemoryLayout<PBRUniforms>.stride,index:0)
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:vertexCount)
        encoder.endEncoding();command.present(drawable);command.commit()
    }
    private func makeShadowPass(texture:MTLTexture)->MTLRenderPassDescriptor {
        let pass=MTLRenderPassDescriptor()
        pass.depthAttachment.texture=texture
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        pass.depthAttachment.clearDepth=1.0
        return pass
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
}
