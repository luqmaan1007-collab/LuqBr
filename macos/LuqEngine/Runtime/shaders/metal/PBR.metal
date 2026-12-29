#include <metal_stdlib>
using namespace metal;
struct Surface { float3 worldPosition; float3 normal; float2 uv; };
struct Material { float4 baseColor; float metallic; float roughness; };
fragment float4 luqPBRFragment(Surface in [[stage_in]],
                              constant Material& material [[buffer(0)]],
                              texture2d<float> baseColorMap [[texture(0)]],
                              sampler texSampler [[sampler(0)]]) {
    float4 base=baseColorMap.sample(texSampler,in.uv)*material.baseColor;
    float3 n=normalize(in.normal);
    float3 l=normalize(float3(0.35,0.8,0.45));
    float ndotl=max(dot(n,l),0.0);
    float rough=max(0.04,material.roughness);
    float specular=pow(max(dot(reflect(-l,n),normalize(float3(0.2,0.4,1.0))),0.0),mix(128.0,4.0,rough));
    float3 diffuse=base.rgb*(0.08+ndotl*(1.0-material.metallic));
    float3 color=diffuse+specular*mix(0.04,base.rgb.r,material.metallic);
    return float4(color,base.a);
}
