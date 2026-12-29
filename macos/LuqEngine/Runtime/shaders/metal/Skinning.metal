#include <metal_stdlib>
using namespace metal;
struct Influence { ushort4 joints; float4 weights; };
struct JointMatrix { float4 c0,c1,c2,c3; };
kernel void luqSkinVertices(device const float4* source [[buffer(0)]],
                            device const Influence* influences [[buffer(1)]],
                            device const JointMatrix* joints [[buffer(2)]],
                            device float4* destination [[buffer(3)]],
                            constant uint& vertexCount [[buffer(4)]],
                            uint id [[thread_position_in_grid]]) {
    if(id>=vertexCount) return;
    Influence skin=influences[id];
    float4 p=float4(0.0);
    for(uint i=0;i<4;i++) {
        float w=skin.weights[i];
        if(w<=0.0) continue;
        JointMatrix m=joints[skin.joints[i]];
        float4x4 transform=float4x4(m.c0,m.c1,m.c2,m.c3);
        p+=(transform*source[id])*w;
    }
    destination[id]=p;
}
