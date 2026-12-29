#include <metal_stdlib>
using namespace metal;
struct Particle { float4 position; float4 previous; float4 normal; };
struct SphereCollider { float4 centerRadius; };
kernel void luqClothSphereCollision(device Particle* particles [[buffer(0)]],
                                    device const SphereCollider* colliders [[buffer(1)]],
                                    constant uint& particleCount [[buffer(2)]],
                                    constant uint& colliderCount [[buffer(3)]],
                                    constant float& particleRadius [[buffer(4)]],
                                    uint id [[thread_position_in_grid]]) {
    if(id>=particleCount) return;
    float3 p=particles[id].position.xyz;
    for(uint i=0;i<colliderCount;i++) {
        float3 delta=p-colliders[i].centerRadius.xyz;
        float d=length(delta),minimum=colliders[i].centerRadius.w+particleRadius;
        if(d<minimum) p=colliders[i].centerRadius.xyz+normalize(delta+float3(0.00001))*minimum;
    }
    particles[id].position.xyz=p;
}
