#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "luq/Backend.hpp"
#include <cstring>
#include <unordered_map>
namespace luq {
namespace {
struct MetalParticle { float position[4]; float previous[4]; float normal[4]; };
struct MetalClothParams { std::uint32_t count; float deltaTime; float damping; float gravity; float wind; };
static const char* shaderSource(){return R"metal(
#include <metal_stdlib>
using namespace metal;
struct Particle { float4 position; float4 previous; float4 normal; };
struct ClothParams { uint count; float deltaTime; float damping; float gravity; float wind; };
kernel void luqClothIntegrate(device Particle* particles [[buffer(0)]],constant ClothParams& params [[buffer(1)]],uint id [[thread_position_in_grid]]) {
 if(id>=params.count)return; Particle p=particles[id];
 float3 velocity=(p.position.xyz-p.previous.xyz)*(1.0-params.damping);p.previous=p.position;
 p.position.xyz+=velocity+float3(params.wind*0.18,params.gravity,params.wind*0.08)*params.deltaTime*params.deltaTime;particles[id]=p;
}
)metal";}
class MetalBackend final:public GraphicsBackend {
public:
 const char* backendName()const noexcept override{return "Metal";}
 RenderCapabilities capabilities()const noexcept override{return {true,true,true,16384};}
 GraphicsAPI api()const noexcept override{return GraphicsAPI::Metal;}
 BackendInfo info()const noexcept override{return {GraphicsAPI::Metal,"Metal",device_!=nil,pipeline_!=nil,true};}
 bool initialize()override{@autoreleasepool{
  device_=MTLCreateSystemDefaultDevice();if(!device_)return false;queue_=[device_ newCommandQueue];if(!queue_)return false;
  NSError* error=nil;NSString* source=[NSString stringWithUTF8String:shaderSource()];
  id<MTLLibrary> library=[device_ newLibraryWithSource:source options:nil error:&error];
  if(!library){NSLog(@"LuqEngine Metal shader compile failed: %@",error);return false;}
  id<MTLFunction> fn=[library newFunctionWithName:@"luqClothIntegrate"];
  pipeline_=[device_ newComputePipelineStateWithFunction:fn error:&error];
  if(!pipeline_){NSLog(@"LuqEngine Metal pipeline failed: %@",error);return false;}return true;
 }}
 void beginFrame()override{if(!command_&&queue_)command_=[queue_ commandBuffer];}
 void endFrame()override{if(command_){[command_ commit];[command_ waitUntilCompleted];command_=nil;}}
 BufferHandle createBuffer(std::size_t bytes,bool)override{if(!device_||!bytes)return{};id<MTLBuffer>b=[device_ newBufferWithLength:bytes options:MTLResourceStorageModeShared];if(!b)return{};auto id=next_++;buffers_.emplace(id,b);return{id};}
 void destroyBuffer(BufferHandle h)noexcept override{buffers_.erase(h.value);}
 bool upload(BufferHandle h,const void*d,std::size_t n,std::size_t o)override{auto i=buffers_.find(h.value);if(i==buffers_.end()||!d||o+n>[i->second length])return false;std::memcpy((std::uint8_t*)i->second.contents+o,d,n);return true;}
 bool readback(BufferHandle h,void*d,std::size_t n,std::size_t o)override{auto i=buffers_.find(h.value);if(i==buffers_.end()||!d||o+n>[i->second length])return false;std::memcpy(d,(const std::uint8_t*)i->second.contents+o,n);return true;}
 bool dispatchClothIntegration(BufferHandle h,std::uint32_t count,float dt,float damping,float gravity,float wind)override{
  auto i=buffers_.find(h.value);if(i==buffers_.end()||!pipeline_||!count||i->second.length<count*sizeof(MetalParticle))return false;
  bool own=command_==nil;if(own)command_=[queue_ commandBuffer];id<MTLComputeCommandEncoder> e=[command_ computeCommandEncoder];if(!e){if(own)command_=nil;return false;}
  MetalClothParams p{count,dt,damping,gravity,wind};[e setComputePipelineState:pipeline_];[e setBuffer:i->second offset:0 atIndex:0];[e setBytes:&p length:sizeof(p) atIndex:1];
  NSUInteger w=pipeline_.threadExecutionWidth;[e dispatchThreadgroups:MTLSizeMake((count+w-1)/w,1,1) threadsPerThreadgroup:MTLSizeMake(w,1,1)];[e endEncoding];
  if(own){[command_ commit];[command_ waitUntilCompleted];command_=nil;}return true;
 }
private:
 id<MTLDevice>device_;id<MTLCommandQueue>queue_;id<MTLCommandBuffer>command_;id<MTLComputePipelineState>pipeline_;
 std::unordered_map<std::uint64_t,id<MTLBuffer>>buffers_;std::uint64_t next_{1};
};
}
std::unique_ptr<GraphicsBackend> createMetalBackend(){return std::make_unique<MetalBackend>();}
}
