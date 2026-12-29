#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "luq/Backend.hpp"
#include <algorithm>
#include <cstring>
#include <unordered_map>

namespace luq {
namespace {
struct MetalParticle { float position[4]; float previous[4]; float normal[4]; };
struct MetalClothParams { std::uint32_t count; float deltaTime; float damping; float gravity; float wind; };
static NSString* shaderSource() {
    return @R"metal(
#include <metal_stdlib>
using namespace metal;
struct Particle { float4 position; float4 previous; float4 normal; };
struct ClothParams { uint count; float deltaTime; float damping; float gravity; float wind; };
kernel void luqClothIntegrate(device Particle* particles [[buffer(0)]], constant ClothParams& params [[buffer(1)]], uint id [[thread_position_in_grid]]) {
    if(id>=params.count) return;
    Particle p=particles[id];
    float3 velocity=(p.position.xyz-p.previous.xyz)*(1.0-params.damping);
    p.previous=p.position;
    p.position.xyz+=velocity+float3(params.wind*0.18,params.gravity,params.wind*0.08)*params.deltaTime*params.deltaTime;
    particles[id]=p;
}
)metal";
}
class MetalBackend final : public GraphicsBackend {
public:
    const char* backendName() const noexcept override { return "Metal"; }
    RenderCapabilities capabilities() const noexcept override { return {true,true,true,16384}; }
    GraphicsAPI api() const noexcept override { return GraphicsAPI::Metal; }
    BackendInfo info() const noexcept override { return {GraphicsAPI::Metal,"Metal",device_!=nil,pipeline_!=nil,true}; }
    bool initialize() override {
        @autoreleasepool {
            device_=MTLCreateSystemDefaultDevice();
            if(!device_) return false;
            queue_=[device_ newCommandQueue];
            if(!queue_) return false;
            NSError* error=nil;
            id<MTLLibrary> library=[device_ newLibraryWithSource:shaderSource() options:nil error:&error];
            if(!library) { NSLog(@"LuqEngine Metal shader compile failed: %@",error); return false; }
            id<MTLFunction> function=[library newFunctionWithName:@"luqClothIntegrate"];
            pipeline_=[device_ newComputePipelineStateWithFunction:function error:&error];
            if(!pipeline_) { NSLog(@"LuqEngine Metal pipeline failed: %@",error); return false; }
            return true;
        }
    }
    void beginFrame() override { if(!command_&&queue_) command_=[queue_ commandBuffer]; }
    void endFrame() override { if(command_){[command_ commit];[command_ waitUntilCompleted];command_=nil;} }
    BufferHandle createBuffer(std::size_t bytes,bool cpuVisible) override {
        if(!device_||bytes==0)return {};
        MTLResourceOptions options=cpuVisible?MTLResourceStorageModeShared:MTLResourceStorageModePrivate;
        id<MTLBuffer> buffer=[device_ newBufferWithLength:bytes options:options];
        if(!buffer)return {};
        auto id=next_++;buffers_.emplace(id,buffer);return {id};
    }
    void destroyBuffer(BufferHandle handle) noexcept override { buffers_.erase(handle.value); }
    bool upload(BufferHandle handle,const void* data,std::size_t bytes,std::size_t offset) override {
        auto it=buffers_.find(handle.value);if(it==buffers_.end()||!data||offset+bytes>[it->second length])return false;
        if(it->second.storageMode!=MTLStorageModeShared)return false;
        std::memcpy(static_cast<std::uint8_t*>(it->second.contents)+offset,data,bytes);return true;
    }
    bool readback(BufferHandle handle,void* data,std::size_t bytes,std::size_t offset) override {
        auto it=buffers_.find(handle.value);if(it==buffers_.end()||!data||offset+bytes>[it->second length])return false;
        if(it->second.storageMode!=MTLStorageModeShared)return false;
        std::memcpy(data,static_cast<const std::uint8_t*>(it->second.contents)+offset,bytes);return true;
    }
    bool dispatchClothIntegration(BufferHandle handle,std::uint32_t count,float dt,float damping,float gravity,float wind) override {
        auto it=buffers_.find(handle.value);if(it==buffers_.end()||!pipeline_||count==0||it->second.length<count*sizeof(MetalParticle))return false;
        bool ownsCommand=command_==nil;
        if(ownsCommand)command_=[queue_ commandBuffer];
        id<MTLComputeCommandEncoder> encoder=[command_ computeCommandEncoder];if(!encoder){if(ownsCommand)command_=nil;return false;}
        MetalClothParams params{count,dt,damping,gravity,wind};
        [encoder setComputePipelineState:pipeline_];
        [encoder setBuffer:it->second offset:0 atIndex:0];
        [encoder setBytes:&params length:sizeof(params) atIndex:1];
        NSUInteger width=pipeline_.threadExecutionWidth;
        NSUInteger groups=(count+width-1)/width;
        [encoder dispatchThreadgroups:MTLSizeMake(groups,1,1) threadsPerThreadgroup:MTLSizeMake(width,1,1)];
        [encoder endEncoding];
        if(ownsCommand){[command_ commit];[command_ waitUntilCompleted];command_=nil;}
        return true;
    }
private:
    id<MTLDevice> device_;
    id<MTLCommandQueue> queue_;
    id<MTLCommandBuffer> command_;
    id<MTLComputePipelineState> pipeline_;
    std::unordered_map<std::uint64_t,id<MTLBuffer>> buffers_;
    std::uint64_t next_{1};
};
}
std::unique_ptr<GraphicsBackend> createMetalBackend(){return std::make_unique<MetalBackend>();}
}
