#include "luq/Backend.hpp"
#include <windows.h>
#include <d3d12.h>
#include <dxgi1_6.h>
#include <d3dcompiler.h>
#include <wrl/client.h>
#include <unordered_map>
#include <vector>
#include <cstring>
using Microsoft::WRL::ComPtr;
namespace luq {
namespace {
struct Particle { float position[4],previous[4],normal[4]; };
struct Params { std::uint32_t count; float dt,damping,gravity,wind; };
struct Buffer { ComPtr<ID3D12Resource> resource; std::uint64_t size{}; };
static const char* shader=R"(
struct Particle { float4 position; float4 previous; float4 normal; };
RWStructuredBuffer<Particle> particles : register(u0);
cbuffer ClothParams : register(b0) { uint count; float deltaTime; float damping; float gravity; float wind; };
[numthreads(128,1,1)]
void main(uint id : SV_DispatchThreadID) {
 if(id>=count)return;
 Particle p=particles[id];
 float3 velocity=(p.position.xyz-p.previous.xyz)*(1.0-damping);
 p.previous=p.position;
 p.position.xyz+=velocity+float3(wind*0.18,gravity,wind*0.08)*deltaTime*deltaTime;
 particles[id]=p;
}
)";
class D3D12Backend final:public GraphicsBackend {
 ComPtr<ID3D12Device> device;ComPtr<ID3D12CommandQueue> queue;ComPtr<ID3D12CommandAllocator> allocator;ComPtr<ID3D12GraphicsCommandList> list;ComPtr<ID3D12Fence> fence;HANDLE eventHandle{};UINT64 fenceValue{};
 ComPtr<ID3D12RootSignature> root;ComPtr<ID3D12PipelineState> pipeline;std::unordered_map<std::uint64_t,Buffer> buffers;std::uint64_t next{1};
 bool wait(){if(!queue||!fence)return false;auto value=++fenceValue;if(FAILED(queue->Signal(fence.Get(),value)))return false;if(fence->GetCompletedValue()<value){if(FAILED(fence->SetEventOnCompletion(value,eventHandle)))return false;WaitForSingleObject(eventHandle,INFINITE);}return true;}
 bool start(){if(FAILED(allocator->Reset()))return false;if(FAILED(list->Reset(allocator.Get(),pipeline.Get())))return false;return true;}
 bool finish(){if(FAILED(list->Close()))return false;ID3D12CommandList* lists[]={list.Get()};queue->ExecuteCommandLists(1,lists);return wait();}
 ComPtr<ID3D12Resource> staging(UINT64 bytes,D3D12_HEAP_TYPE type,D3D12_RESOURCE_STATES state){D3D12_HEAP_PROPERTIES hp{};hp.Type=type;D3D12_RESOURCE_DESC d{};d.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;d.Width=bytes;d.Height=1;d.DepthOrArraySize=1;d.MipLevels=1;d.SampleDesc.Count=1;d.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;ComPtr<ID3D12Resource> r;if(FAILED(device->CreateCommittedResource(&hp,D3D12_HEAP_FLAG_NONE,&d,state,nullptr,IID_PPV_ARGS(&r))))return{};return r;}
public:
 ~D3D12Backend()override{if(eventHandle)CloseHandle(eventHandle);}
 const char* backendName()const noexcept override{return "Direct3D 12";}
 RenderCapabilities capabilities()const noexcept override{return {true,true,true,16384};}
 GraphicsAPI api()const noexcept override{return GraphicsAPI::Direct3D12;}
 BackendInfo info()const noexcept override{return {api(),"Direct3D 12",device!=nullptr,pipeline!=nullptr,false};}
 bool initialize()override{
  if(FAILED(D3D12CreateDevice(nullptr,D3D_FEATURE_LEVEL_11_0,IID_PPV_ARGS(&device))))return false;
  D3D12_COMMAND_QUEUE_DESC q{};q.Type=D3D12_COMMAND_LIST_TYPE_COMPUTE;if(FAILED(device->CreateCommandQueue(&q,IID_PPV_ARGS(&queue))))return false;
  if(FAILED(device->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_COMPUTE,IID_PPV_ARGS(&allocator))))return false;
  if(FAILED(device->CreateCommandList(0,D3D12_COMMAND_LIST_TYPE_COMPUTE,allocator.Get(),nullptr,IID_PPV_ARGS(&list))))return false;list->Close();
  if(FAILED(device->CreateFence(0,D3D12_FENCE_FLAG_NONE,IID_PPV_ARGS(&fence))))return false;eventHandle=CreateEvent(nullptr,FALSE,FALSE,nullptr);if(!eventHandle)return false;
  D3D12_ROOT_PARAMETER params[2]{};
  D3D12_DESCRIPTOR_RANGE range{};range.RangeType=D3D12_DESCRIPTOR_RANGE_TYPE_UAV;range.NumDescriptors=1;range.BaseShaderRegister=0;
  params[0].ParameterType=D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE;params[0].DescriptorTable.NumDescriptorRanges=1;params[0].DescriptorTable.pDescriptorRanges=&range;params[0].ShaderVisibility=D3D12_SHADER_VISIBILITY_ALL;
  params[1].ParameterType=D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS;params[1].Constants.ShaderRegister=0;params[1].Constants.Num32BitValues=5;params[1].ShaderVisibility=D3D12_SHADER_VISIBILITY_ALL;
  D3D12_ROOT_SIGNATURE_DESC rd{};rd.NumParameters=2;rd.pParameters=params;rd.Flags=D3D12_ROOT_SIGNATURE_FLAG_NONE;ComPtr<ID3DBlob> serialized,error;
  if(FAILED(D3D12SerializeRootSignature(&rd,D3D_ROOT_SIGNATURE_VERSION_1,&serialized,&error)))return false;
  if(FAILED(device->CreateRootSignature(0,serialized->GetBufferPointer(),serialized->GetBufferSize(),IID_PPV_ARGS(&root))))return false;
  ComPtr<ID3DBlob> bytecode;if(FAILED(D3DCompile(shader,std::strlen(shader),nullptr,nullptr,nullptr,"main","cs_5_1",D3DCOMPILE_OPTIMIZATION_LEVEL3,0,&bytecode,&error)))return false;
  D3D12_COMPUTE_PIPELINE_STATE_DESC pd{};pd.pRootSignature=root.Get();pd.CS={bytecode->GetBufferPointer(),bytecode->GetBufferSize()};return SUCCEEDED(device->CreateComputePipelineState(&pd,IID_PPV_ARGS(&pipeline)));
 }
 void beginFrame()override{}void endFrame()override{}
 BufferHandle createBuffer(std::size_t bytes,bool)override{
  if(!device||!bytes)return{};D3D12_HEAP_PROPERTIES hp{};hp.Type=D3D12_HEAP_TYPE_DEFAULT;D3D12_RESOURCE_DESC d{};d.Dimension=D3D12_RESOURCE_DIMENSION_BUFFER;d.Width=bytes;d.Height=1;d.DepthOrArraySize=1;d.MipLevels=1;d.SampleDesc.Count=1;d.Layout=D3D12_TEXTURE_LAYOUT_ROW_MAJOR;d.Flags=D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS;
  Buffer b{};b.size=bytes;if(FAILED(device->CreateCommittedResource(&hp,D3D12_HEAP_FLAG_NONE,&d,D3D12_RESOURCE_STATE_UNORDERED_ACCESS,nullptr,IID_PPV_ARGS(&b.resource))))return{};auto id=next++;buffers.emplace(id,b);return{id};
 }
 void destroyBuffer(BufferHandle h)noexcept override{buffers.erase(h.value);}
 bool upload(BufferHandle h,const void*data,std::size_t bytes,std::size_t offset)override{
  auto i=buffers.find(h.value);if(i==buffers.end()||!data||offset+bytes>i->second.size)return false;auto s=staging(bytes,D3D12_HEAP_TYPE_UPLOAD,D3D12_RESOURCE_STATE_GENERIC_READ);if(!s)return false;void*p=nullptr;D3D12_RANGE r{0,0};if(FAILED(s->Map(0,&r,&p)))return false;std::memcpy(p,data,bytes);s->Unmap(0,nullptr);if(!start())return false;
  D3D12_RESOURCE_BARRIER b{};b.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;b.Transition.pResource=i->second.resource.Get();b.Transition.StateBefore=D3D12_RESOURCE_STATE_UNORDERED_ACCESS;b.Transition.StateAfter=D3D12_RESOURCE_STATE_COPY_DEST;b.Transition.Subresource=D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;list->ResourceBarrier(1,&b);list->CopyBufferRegion(i->second.resource.Get(),offset,s.Get(),0,bytes);std::swap(b.Transition.StateBefore,b.Transition.StateAfter);list->ResourceBarrier(1,&b);return finish();
 }
 bool readback(BufferHandle h,void*data,std::size_t bytes,std::size_t offset)override{
  auto i=buffers.find(h.value);if(i==buffers.end()||!data||offset+bytes>i->second.size)return false;auto s=staging(bytes,D3D12_HEAP_TYPE_READBACK,D3D12_RESOURCE_STATE_COPY_DEST);if(!s||!start())return false;
  D3D12_RESOURCE_BARRIER b{};b.Type=D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;b.Transition.pResource=i->second.resource.Get();b.Transition.StateBefore=D3D12_RESOURCE_STATE_UNORDERED_ACCESS;b.Transition.StateAfter=D3D12_RESOURCE_STATE_COPY_SOURCE;b.Transition.Subresource=D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;list->ResourceBarrier(1,&b);list->CopyBufferRegion(s.Get(),0,i->second.resource.Get(),offset,bytes);std::swap(b.Transition.StateBefore,b.Transition.StateAfter);list->ResourceBarrier(1,&b);if(!finish())return false;
  void*p=nullptr;D3D12_RANGE range{0,bytes};if(FAILED(s->Map(0,&range,&p)))return false;std::memcpy(data,p,bytes);D3D12_RANGE written{0,0};s->Unmap(0,&written);return true;
 }
 bool dispatchClothIntegration(BufferHandle h,std::uint32_t count,float dt,float damping,float gravity,float wind)override{
  auto i=buffers.find(h.value);if(i==buffers.end()||!pipeline||!count||i->second.size<count*sizeof(Particle)||!start())return false;
  D3D12_DESCRIPTOR_HEAP_DESC hd{};hd.Type=D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV;hd.NumDescriptors=1;hd.Flags=D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE;ComPtr<ID3D12DescriptorHeap> heap;if(FAILED(device->CreateDescriptorHeap(&hd,IID_PPV_ARGS(&heap))))return false;
  D3D12_UNORDERED_ACCESS_VIEW_DESC ud{};ud.ViewDimension=D3D12_UAV_DIMENSION_BUFFER;ud.Format=DXGI_FORMAT_UNKNOWN;ud.Buffer.NumElements=static_cast<UINT>(i->second.size/sizeof(Particle));ud.Buffer.StructureByteStride=sizeof(Particle);
  device->CreateUnorderedAccessView(i->second.resource.Get(),nullptr,&ud,heap->GetCPUDescriptorHandleForHeapStart());
  ID3D12DescriptorHeap* heaps[]={heap.Get()};list->SetDescriptorHeaps(1,heaps);list->SetPipelineState(pipeline.Get());list->SetComputeRootSignature(root.Get());list->SetComputeRootDescriptorTable(0,heap->GetGPUDescriptorHandleForHeapStart());Params p{count,dt,damping,gravity,wind};list->SetComputeRoot32BitConstants(1,5,&p,0);list->Dispatch((count+127)/128,1,1);return finish();
 }
};
}
std::unique_ptr<GraphicsBackend> createDirect3D12Backend(){return std::make_unique<D3D12Backend>();}
}
