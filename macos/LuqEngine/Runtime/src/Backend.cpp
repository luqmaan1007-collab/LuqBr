#include "luq/Backend.hpp"
namespace luq {
BackendInfo queryBackend(GraphicsAPI api) noexcept {
#if defined(__APPLE__)
    if(api==GraphicsAPI::Metal) return {api,"Metal",true,true,true};
#elif defined(_WIN32)
    if(api==GraphicsAPI::Direct3D12) return {api,"Direct3D 12",true,true,true};
#endif
    if(api==GraphicsAPI::Vulkan) return {api,"Vulkan",false,false,false};
    if(api==GraphicsAPI::Metal) return {api,"Metal",false,false,false};
    return {api,"Direct3D 12",false,false,false};
}
}
