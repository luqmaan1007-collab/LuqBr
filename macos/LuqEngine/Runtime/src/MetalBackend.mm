#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "luq/Backend.hpp"
#include <algorithm>
#include <cstring>
#include <unordered_map>

namespace luq {
namespace {
struct MetalClothParams { std::uint32_t count; float deltaTime; float damping; float gravity; float wind; };
struct MetalSelfParams { std::uint32_t count; std::uint32_t columns; std::uint32_t rows; std::uint32_t pinTopRow; float radius; };
struct MetalTriangleParams { std::uint32_t count; std::uint32_t triangleCount; std::uint32_t columns; std::uint32_t pinTopRow; float radius; };
struct MetalSkinParams { std::uint32_t vertexCount; std::uint32_t jointCount; };
static NSString* shaderSource() {
return [NSString stringWithUTF8String:R"metal(
#include <metal_stdlib>
using namespace metal;
struct Particle { float4 position; float4 previous; float4 normal; };
struct ClothParams { uint count; float deltaTime; float damping; float gravity; float wind; };
struct SelfParams { uint count; uint columns; uint rows; uint pinTopRow; float radius; };
struct Triangle { float4 a; float4 b; float4 c; float4 normal; };
struct TriangleParams { uint count; uint triangleCount; uint columns; uint pinTopRow; float radius; };
struct SkinVertex { float4 position; float4 normal; uint4 joints; float4 weights; };
struct SkinParams { uint vertexCount; uint jointCount; };

kernel void luqClothIntegrate(device Particle* particles [[buffer(0)]],constant ClothParams& p [[buffer(1)]],uint id [[thread_position_in_grid]]) {
 if(id>=p.count)return;Particle v=particles[id];float3 velocity=(v.position.xyz-v.previous.xyz)*(1.0-p.damping);v.previous=v.position;
 v.position.xyz+=velocity+float3(p.wind*0.18,p.gravity,p.wind*0.08)*p.deltaTime*p.deltaTime;particles[id]=v;
}
kernel void luqSkinVertices(device SkinVertex* vertices [[buffer(0)]],device const float4x4* joints [[buffer(1)]],constant SkinParams& p [[buffer(2)]],uint id [[thread_position_in_grid]]) {
 if(id>=p.vertexCount)return;SkinVertex v=vertices[id];float4 skinned=float4(0);float3 normal=float3(0);float total=0;
 for(uint i=0;i<4;i++){float w=max(0.0,v.weights[i]);uint j=min(v.joints[i],p.jointCount-1);if(w>0){skinned+=(joints[j]*v.position)*w;normal+=((float3x3)joints[j])*v.normal.xyz*w;total+=w;}}
 if(total>0){v.position=skinned/total;v.normal=float4(normalize(normal),v.normal.w);}vertices[id]=v;
}
kernel void luqClothSelfCollision(device const Particle* input [[buffer(0)]],device Particle* output [[buffer(1)]],constant SelfParams& p [[buffer(2)]],uint id [[thread_position_in_grid]]) {
 if(id>=p.count)return;Particle v=input[id];uint row=id/max(1u,p.columns);
 if(!(p.pinTopRow!=0&&row==0)){float3 correction=float3(0);float minimum=p.radius*2.0;
  for(uint j=0;j<p.count;j++){if(j==id)continue;int2 a=int2(int(id%p.columns),int(row)),b=int2(int(j%p.columns),int(j/max(1u,p.columns)));if(abs(a.x-b.x)<=1&&abs(a.y-b.y)<=1)continue;
   float3 delta=v.position.xyz-input[j].position.xyz;float d=length(delta);if(d>1e-6&&d<minimum)correction+=delta/d*((minimum-d)*0.5);}
  v.position.xyz+=correction;
 }output[id]=v;
}
float3 closestTriangle(float3 p,float3 a,float3 b,float3 c) {
 float3 ab=b-a,ac=c-a,ap=p-a;float d1=dot(ab,ap),d2=dot(ac,ap);if(d1<=0&&d2<=0)return a;
 float3 bp=p-b;float d3=dot(ab,bp),d4=dot(ac,bp);if(d3>=0&&d4<=d3)return b;
 float vc=d1*d4-d3*d2;if(vc<=0&&d1>=0&&d3<=0)return a+ab*(d1/(d1-d3));
 float3 cp=p-c;float d5=dot(ab,cp),d6=dot(ac,cp);if(d6>=0&&d5<=d6)return c;
 float vb=d5*d2-d1*d6;if(vb<=0&&d2>=0&&d6<=0)return a+ac*(d2/(d2-d6));
 float va=d3*d6-d5*d4;if(va<=0&&(d4-d3)>=0&&(d5-d6)>=0)return b+(c-b)*((d4-d3)/((d4-d3)+(d5-d6)));
 float inv=1.0/max(1e-8,va+vb+vc),v=vb*inv,w=vc*inv;return a+ab*v+ac*w;
}
kernel void luqClothTriangleCollision(device Particle* particles [[buffer(0)]],device const Triangle* triangles [[buffer(1)]],constant TriangleParams& p [[buffer(2)]],uint id [[thread_position_in_grid]]) {
 if(id>=p.count)return;uint row=id/max(1u,p.columns);if(p.pinTopRow!=0&&row==0)return;
 Particle v=particles[id];float3 position=v.position.xyz;
 for(uint i=0;i<p.triangleCount;i++){Triangle t=triangles[i];float3 q=closestTriangle(position,t.a.xyz,t.b.xyz,t.c.xyz),n=normalize(t.normal.xyz);float sd=dot(position-q,n);
  if(abs(sd)<p.radius)position=q+n*(sd>=0?1.0:-1.0)*p.radius;
 }
 v.position.xyz=position;particles[id]=v;
}
)metal"];
}
}
class MetalBackend final : public GraphicsBackend {
public:
 const char* backendName()const noexcept override{return "Metal";}
 RenderCapabilities capabilities()const noexcept override{return {true,true,true,16384};}
 GraphicsAPI api()const noexcept override{return GraphicsAPI::Metal;}
 BackendInfo info()const noexcept override{return {GraphicsAPI::Metal,"Metal",device_!=nil,pipeline_!=nil,false};}
 bool initialize()override{
  @autoreleasepool{device_=MTLCreateSystemDefaultDevice();if(!device_)return false;queue_=[device_ newCommandQueue];if(!queue_)return false;NSError* error=nil;
   id<MTLLibrary> library=[device_ newLibraryWithSource:shaderSource() options:nil error:&error];if(!library){NSLog(@"LuqEngine Metal shader compile failed: %@",error);return false;}
   auto make=[&](NSString* name){id<MTLFunction> f=[library newFunctionWithName:name];return f?[device_ newComputePipelineStateWithFunction:f error:&error]:nil;};
   pipeline_=make(@"luqClothIntegrate");skinPipeline_=make(@"luqSkinVertices");selfPipeline_=make(@"luqClothSelfCollision");trianglePipeline_=make(@"luqClothTriangleCollision");
   if(!pipeline_||!skinPipeline_||!selfPipeline_||!trianglePipeline_){NSLog(@"LuqEngine Metal compute pipeline failed: %@",error);return false;}return true;
  }
 }
 void beginFrame()override{if(!command_&&queue_)command_=[queue_ commandBuffer];}
 void endFrame()override{if(command_){[command_ commit];[command_ waitUntilCompleted];command_=nil;}}
 BufferHandle createBuffer(std::size_t bytes,bool cpuVisible)override{
  if(!device_||bytes==0)return{};id<MTLBuffer> b=[device_ newBufferWithLength:bytes options:cpuVisible?MTLResourceStorageModeShared:MTLResourceStorageModePrivate];if(!b)return{};
  auto id=next_++;buffers_.emplace(id,b);return{id};
 }
 void destroyBuffer(BufferHandle h)noexcept override{buffers_.erase(h.value);}
 bool upload(BufferHandle h,const void* data,std::size_t bytes,std::size_t offset)override{
  auto i=buffers_.find(h.value);if(i==buffers_.end()||!data||offset+bytes>[i->second length]||i->second.storageMode!=MTLStorageModeShared)return false;
  std::memcpy(static_cast<std::uint8_t*>(i->second.contents)+offset,data,bytes);return true;
 }
 bool readback(BufferHandle h,void* data,std::size_t bytes,std::size_t offset)override{
  auto i=buffers_.find(h.value);if(i==buffers_.end()||!data||offset+bytes>[i->second length]||i->second.storageMode!=MTLStorageModeShared)return false;
  std::memcpy(data,static_cast<const std::uint8_t*>(i->second.contents)+offset,bytes);return true;
 }
 bool dispatchClothIntegration(BufferHandle h,std::uint32_t count,float dt,float damping,float gravity,float wind)override{
  auto i=buffers_.find(h.value);if(i==buffers_.end()||!pipeline_||!count||i->second.length<count*sizeof(GpuClothParticle))return false;
  MetalClothParams p{count,dt,damping,gravity,wind};return dispatch(pipeline_,count,[&](id<MTLComputeCommandEncoder> e){[e setBuffer:i->second offset:0 atIndex:0];[e setBytes:&p length:sizeof(p) atIndex:1];});
 }
 bool dispatchSkinning(BufferHandle vh,BufferHandle jh,std::uint32_t count,std::uint32_t jointCount)override{
  auto v=buffers_.find(vh.value),j=buffers_.find(jh.value);if(v==buffers_.end()||j==buffers_.end()||!count||!jointCount||v->second.length<count*sizeof(GpuSkinVertex)||j->second.length<jointCount*sizeof(Mat4))return false;
  MetalSkinParams p{count,jointCount};return dispatch(skinPipeline_,count,[&](id<MTLComputeCommandEncoder> e){[e setBuffer:v->second offset:0 atIndex:0];[e setBuffer:j->second offset:0 atIndex:1];[e setBytes:&p length:sizeof(p) atIndex:2];});
 }
 bool dispatchClothSelfCollision(BufferHandle ph,BufferHandle sh,std::uint32_t count,std::uint32_t columns,std::uint32_t rows,float radius,bool pinTop)override{
  auto a=buffers_.find(ph.value),b=buffers_.find(sh.value);if(a==buffers_.end()||b==buffers_.end()||!count||!columns||!rows||a->second.length<count*sizeof(GpuClothParticle)||b->second.length<count*sizeof(GpuClothParticle))return false;
  MetalSelfParams p{count,columns,rows,pinTop?1u:0u,radius};return dispatch(selfPipeline_,count,[&](id<MTLComputeCommandEncoder> e){[e setBuffer:a->second offset:0 atIndex:0];[e setBuffer:b->second offset:0 atIndex:1];[e setBytes:&p length:sizeof(p) atIndex:2];});
 }
 bool dispatchClothTriangleCollision(BufferHandle ph,BufferHandle th,std::uint32_t count,std::uint32_t triangleCount,std::uint32_t columns,float radius,bool pinTop)override{
  auto a=buffers_.find(ph.value),b=buffers_.find(th.value);if(a==buffers_.end()||b==buffers_.end()||!count||!triangleCount||!columns||a->second.length<count*sizeof(GpuClothParticle)||b->second.length<triangleCount*sizeof(GpuClothTriangle))return false;
  MetalTriangleParams p{count,triangleCount,columns,pinTop?1u:0u,radius};return dispatch(trianglePipeline_,count,[&](id<MTLComputeCommandEncoder> e){[e setBuffer:a->second offset:0 atIndex:0];[e setBuffer:b->second offset:0 atIndex:1];[e setBytes:&p length:sizeof(p) atIndex:2];});
 }
private:
 template<class F> bool dispatch(id<MTLComputePipelineState> pipeline,std::uint32_t count,F bind){
  if(!pipeline||!queue_)return false;bool own=command_==nil;id<MTLCommandBuffer> cmd=own?[queue_ commandBuffer]:command_;if(!cmd)return false;
  id<MTLComputeCommandEncoder> e=[cmd computeCommandEncoder];if(!e)return false;[e setComputePipelineState:pipeline];bind(e);
  NSUInteger w=pipeline.threadExecutionWidth,g=(count+w-1)/w;[e dispatchThreadgroups:MTLSizeMake(g,1,1) threadsPerThreadgroup:MTLSizeMake(w,1,1)];[e endEncoding];
  if(own){[cmd commit];[cmd waitUntilCompleted];return cmd.status==MTLCommandBufferStatusCompleted;}return true;
 }
 id<MTLDevice> device_;id<MTLCommandQueue> queue_;id<MTLCommandBuffer> command_;
 id<MTLComputePipelineState> pipeline_,skinPipeline_,selfPipeline_,trianglePipeline_;
 std::unordered_map<std::uint64_t,id<MTLBuffer>> buffers_;std::uint64_t next_{1};
};
std::unique_ptr<GraphicsBackend> createMetalBackend(){return std::make_unique<MetalBackend>();}
}
