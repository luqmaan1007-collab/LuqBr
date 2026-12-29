#include <metal_stdlib>
using namespace metal;
struct Particle { float4 position; float4 previous; float4 normal; };
struct ClothParams { uint count; float deltaTime; float damping; float gravity; float wind; };
kernel void luqClothIntegrate(device Particle* particles [[buffer(0)]],
                              constant ClothParams& params [[buffer(1)]],
                              uint id [[thread_position_in_grid]]) {
    if (id >= params.count) return;
    Particle p = particles[id];
    float3 velocity = (p.position.xyz - p.previous.xyz) * (1.0 - params.damping);
    p.previous = p.position;
    p.position.xyz += velocity + float3(params.wind * 0.18, params.gravity, params.wind * 0.08) * params.deltaTime * params.deltaTime;
    particles[id] = p;
}
