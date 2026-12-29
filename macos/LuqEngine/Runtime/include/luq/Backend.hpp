#pragma once
#include "Runtime.hpp"
#include <cstddef>
#include <cstdint>
#include <memory>
#include <string_view>
namespace luq {
enum class GraphicsAPI : std::uint8_t { Metal, Vulkan, Direct3D12 };
enum class ResourceState : std::uint8_t { Undefined, CopySource, CopyDestination, ShaderRead, UnorderedAccess, RenderTarget, Present };
struct BufferHandle { std::uint64_t value{}; explicit operator bool() const noexcept { return value!=0; } };
struct TextureHandle { std::uint64_t value{}; explicit operator bool() const noexcept { return value!=0; } };
struct ComputeDispatch { std::uint32_t groupsX{1},groupsY{1},groupsZ{1}; };
struct BackendInfo { GraphicsAPI api; std::string_view name; bool available; bool compute; bool presentation; };
class GraphicsBackend : public RenderDevice {
public:
 virtual GraphicsAPI api() const noexcept=0;
 virtual BackendInfo info() const noexcept=0;
 virtual BufferHandle createBuffer(std::size_t bytes,bool cpuVisible)=0;
 virtual void destroyBuffer(BufferHandle buffer) noexcept=0;
 virtual bool upload(BufferHandle buffer,const void* data,std::size_t bytes,std::size_t offset=0)=0;
 virtual bool readback(BufferHandle buffer,void* data,std::size_t bytes,std::size_t offset=0)=0;
 virtual bool dispatchClothIntegration(BufferHandle particles,std::uint32_t count,float dt,float damping,float gravity,float wind)=0;
};
BackendInfo queryBackend(GraphicsAPI api) noexcept;
std::unique_ptr<GraphicsBackend> createMetalBackend();
std::unique_ptr<GraphicsBackend> createVulkanBackend();
std::unique_ptr<GraphicsBackend> createDirect3D12Backend();
std::unique_ptr<GraphicsBackend> createGraphicsBackend(GraphicsAPI api);
}
