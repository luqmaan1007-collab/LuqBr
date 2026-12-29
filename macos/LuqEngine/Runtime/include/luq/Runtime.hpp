#pragma once
#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace luq {
struct Vec2 { float x{}, y{}; };
struct Vec3 { float x{}, y{}, z{}; };
struct Quat { float x{}, y{}, z{}, w{1}; };
struct Mat4 { std::array<float,16> v{}; static Mat4 identity(); };
struct Transform { Vec3 position{}; Quat rotation{}; Vec3 scale{1,1,1}; };

struct PBRMaterial {
    Vec3 baseColor{0.8f,0.8f,0.8f};
    float metallic{0.0f};
    float roughness{0.5f};
    float ambientOcclusion{1.0f};
    std::string baseColorTexture;
    std::string normalTexture;
    std::string metallicRoughnessTexture;
};

enum class LightType : std::uint8_t { Directional, Point, Spot };
struct Light {
    LightType type{LightType::Directional};
    Vec3 color{1,1,1};
    Vec3 position{};
    Vec3 direction{0,-1,0};
    float intensity{1.0f};
    float range{10.0f};
};

struct RenderCapabilities {
    bool computeShaders{};
    bool instancing{};
    bool textureCompression{};
    std::uint32_t maxTextureSize{2048};
};

class RenderDevice {
public:
    virtual ~RenderDevice() = default;
    virtual const char* backendName() const noexcept = 0;
    virtual RenderCapabilities capabilities() const noexcept = 0;
    virtual bool initialize() = 0;
    virtual void beginFrame() = 0;
    virtual void endFrame() = 0;
};

class Runtime {
public:
    void setDevice(RenderDevice* device) noexcept { device_ = device; }
    RenderDevice* device() const noexcept { return device_; }
    void addLight(const Light& light) { lights_.push_back(light); }
    const std::vector<Light>& lights() const noexcept { return lights_; }
private:
    RenderDevice* device_{};
    std::vector<Light> lights_;
};
}
