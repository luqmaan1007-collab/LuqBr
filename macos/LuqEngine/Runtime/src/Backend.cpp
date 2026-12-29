#include "luq/Backend.hpp"
namespace luq {
#if !defined(__APPLE__)
std::unique_ptr<GraphicsBackend> createMetalBackend(){return {};}
#endif
#if !defined(LUQ_HAS_VULKAN)
std::unique_ptr<GraphicsBackend> createVulkanBackend(){return {};}
#endif
#if !defined(_WIN32)
std::unique_ptr<GraphicsBackend> createDirect3D12Backend(){return {};}
#endif
BackendInfo queryBackend(GraphicsAPI api) noexcept {
    switch(api) {
        case GraphicsAPI::Metal: return {api,"Metal",
#if defined(__APPLE__)
            true,
#else
            false,
#endif
            true,true};
        case GraphicsAPI::Vulkan: return {api,"Vulkan",
#if defined(LUQ_HAS_VULKAN)
            true,
#else
            false,
#endif
            true,false};
        case GraphicsAPI::Direct3D12: return {api,"Direct3D 12",
#if defined(_WIN32)
            true,
#else
            false,
#endif
            true,true};
    }
    return {api,"Unknown",false,false,false};
}
std::unique_ptr<GraphicsBackend> createGraphicsBackend(GraphicsAPI api) {
    switch(api) {
        case GraphicsAPI::Metal:return createMetalBackend();
        case GraphicsAPI::Vulkan:return createVulkanBackend();
        case GraphicsAPI::Direct3D12:return createDirect3D12Backend();
    }
    return {};
}
}
