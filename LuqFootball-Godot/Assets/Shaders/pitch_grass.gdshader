shader_type spatial;
render_mode cull_back;

varying vec3 world_position;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 field_uv = world_position.xz;
    float broad_variation = noise2(field_uv * 0.18);
    float fine_variation = noise2(field_uv * 2.8);
    float blade_detail = noise2(field_uv * 19.0);
    float mowing = 0.5 + 0.5 * sin((field_uv.x + 52.0) * 0.42);
    float wear = smoothstep(0.58, 0.92, noise2(field_uv * 0.075 + vec2(17.0, 9.0)));
    vec3 dark_grass = vec3(0.018, 0.105, 0.035);
    vec3 light_grass = vec3(0.075, 0.265, 0.075);
    vec3 color = mix(dark_grass, light_grass, clamp(0.24 + broad_variation * 0.42 + mowing * 0.18, 0.0, 1.0));
    color *= 0.91 + fine_variation * 0.17;
    color *= 0.96 + blade_detail * 0.08;
    color = mix(color, vec3(0.16, 0.19, 0.075), wear * 0.22);
    ALBEDO = color;
    ROUGHNESS = 0.94;
}
