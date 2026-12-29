#include "luq/Backend.hpp"
namespace luq {
#if !defined(__APPLE__)
std::unique_ptr<GraphicsBackend> createMetalBackend(){return {};}
#endif
std::unique_ptr<GraphicsBackend> createVulkanBackend(){return {};}
std::unique_ptr<GraphicsBackend> createDirect3D12Backend(){return {};}
BackendInfo queryBackend(GraphicsAPI api) noexcept {
    switch(api) {
        case GraphicsAPI::Metal:
#if defined(__APPLE__)
            return {api,"Metal",true,true,false};
#else
            return {api,"Metal",false,false,false};
#endif
        case GraphicsAPI::Vulkan: return {api,"Vulkan",false,false,false};
        case GraphicsAPI::Direct3D12: return {api,"Direct3D 12",false,false,false};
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
