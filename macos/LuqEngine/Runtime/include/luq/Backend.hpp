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
struct GpuSkinVertex { float position[4]; float normal[4]; std::uint32_t joints[4]; float weights[4]; };
struct GpuClothParticle { float position[4]; float previous[4]; float normal[4]; };
struct GpuClothTriangle { float a[4]; float b[4]; float c[4]; float normal[4]; };
class GraphicsBackend : public RenderDevice {
public:
    virtual GraphicsAPI api() const noexcept = 0;
    virtual BackendInfo info() const noexcept = 0;
    virtual BufferHandle createBuffer(std::size_t bytes,bool cpuVisible) = 0;
    virtual void destroyBuffer(BufferHandle buffer) noexcept = 0;
    virtual bool upload(BufferHandle buffer,const void* data,std::size_t bytes,std::size_t offset=0) = 0;
    virtual bool readback(BufferHandle buffer,void* data,std::size_t bytes,std::size_t offset=0) = 0;
    virtual bool dispatchClothIntegration(BufferHandle particles,std::uint32_t count,float dt,float damping,float gravity,float wind) = 0;
    virtual bool dispatchSkinning(BufferHandle vertices,BufferHandle jointMatrices,std::uint32_t vertexCount,std::uint32_t jointCount) = 0;
    virtual bool dispatchClothSelfCollision(BufferHandle particles,BufferHandle scratch,std::uint32_t count,std::uint32_t columns,std::uint32_t rows,float radius,bool pinTopRow) = 0;
    virtual bool dispatchClothTriangleCollision(BufferHandle particles,BufferHandle triangles,std::uint32_t count,std::uint32_t triangleCount,std::uint32_t columns,float radius,bool pinTopRow) = 0;
};
std::unique_ptr<GraphicsBackend> createMetalBackend();
std::unique_ptr<GraphicsBackend> createVulkanBackend();
std::unique_ptr<GraphicsBackend> createDirect3D12Backend();
BackendInfo queryBackend(GraphicsAPI api) noexcept;
std::unique_ptr<GraphicsBackend> createGraphicsBackend(GraphicsAPI api);
}
