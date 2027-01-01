#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 area;
    vec4 whole;
    float qt_Opacity;
    float keep;
    float feather;
    float cut;
    float mapped;
};

layout(binding = 1) uniform sampler2D back;
layout(binding = 2) uniform sampler2D near;
layout(binding = 3) uniform sampler2D map;

void main() {
    vec4 b = texture(back, qt_TexCoord0);
    vec2 p = (qt_TexCoord0 - area.xy) / area.zw;
    vec2 q = clamp((qt_TexCoord0 - whole.xy) / whole.zw, 0.0, 1.0);
    vec2 e = min(p, 1.0 - p);
    float inner = clamp(min(e.x, e.y) / max(feather, 0.0001), 0.0, 1.0);
    vec4 n = texture(near, clamp(p, 0.0, 1.0)) * inner;
    float far = mapped * smoothstep(cut - 0.035, cut + 0.025, texture(map, q).r) * (1.0 - inner);
    fragColor = (b * (1.0 - keep * (n.a + far)) + n * b.a * keep) * qt_Opacity;
}
