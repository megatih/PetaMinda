#include <metal_stdlib>
using namespace metal;

struct Solid {
    float4 point;
    float4 normal;
    float4 color;
};

struct Camera {
    float4x4 projection;
    float4 eye;
    float4 sky;
    float4 horizon;
    float4 floor;
    float4 light;
};

struct Vertex {
    float4 position [[position]];
    float3 normal;
    float3 view;
    float3 tint;
    float selection;
};

struct Backdrop {
    float4 position [[position]];
    float2 xy;
};

vertex Backdrop environmentVertex(uint index [[vertex_id]]) {
    float2 point = float2(index == 1 ? 3 : -1, index == 2 ? 3 : -1);
    return {float4(point, 0., 1.), point};
}

fragment float4 environmentColor(Backdrop surface [[stage_in]],constant Camera &camera [[buffer(1)]]) {
    float2 p = surface.xy;
    float level = clamp(p.y + camera.floor.w, -1.f, 1.1f);
    float3 base = mix(camera.floor.rgb,camera.horizon.rgb,smoothstep(-1.f,0.16f,level));
    base = mix(base,camera.sky.rgb,smoothstep(-0.17f,1.16f,level));
    float2 center = p - camera.light.xy;
    float bloom = exp2(-2.5f*dot(center,center));
    base += bloom * camera.light.z * camera.horizon.rgb;
    base *= 1.0f - dot(p,p)*0.026f;
    return float4(saturate(base),1.);
}

vertex Vertex spaceVertex(uint index [[vertex_id]],constant Camera &camera [[buffer(1)]],
                          const device Solid *geometry [[buffer(0)]],const device uchar *visibility [[buffer(2)]]) {
    Solid v = geometry[index];
    uchar state = visibility[uint(v.point.w)];
    bool hidden = state == 0 || visibility[uint(v.normal.w)] == 0;
    Vertex out;
    out.position = hidden ? float4(-2.f,-2.f,-1.f,1.f) : camera.projection*float4(v.point.xyz,1.f);
    out.normal = v.normal.xyz;
    out.view = camera.eye.xyz - v.point.xyz;
    out.tint = v.color.rgb;
    out.selection = state > 1 ? 1.f : 0.f;
    return out;
}

fragment float4 spaceColor(Vertex v [[stage_in]],constant Camera &camera [[buffer(1)]]) {
    float3 n = normalize(v.normal);
    float3 eye = normalize(v.view);
    float3 key = normalize(float3(-0.49f,0.84f,0.57f));
    float3 side = normalize(float3(0.93f,0.17f,-0.37f));
    float k = saturate(dot(n,key));
    float s = saturate(dot(n,side));
    float gloss = pow(saturate(dot(normalize(key + eye),n)),32.f);
    float edge = pow(1.f-saturate(dot(n,eye)),2.7f);
    float3 reflected = mix(camera.floor.rgb,camera.horizon.rgb,n.y*0.5f+0.5f);
    float3 rgb = v.tint * (0.51f + 0.46f*k + 0.15f*s + 0.085f*n.y);
    rgb += 0.16f*gloss + 0.12f*edge*reflected + 0.067f*reflected;
    rgb = mix(rgb, float3(1.f,0.74f,0.17f),v.selection*(0.16f+0.68f*edge));
    return float4(saturate(rgb),1.);
}
