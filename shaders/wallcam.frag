#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 view;
    vec2 aim;
    vec2 shift;
    float zoom;
    float depthMix;
    vec4 hole;
    float holeOn;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D depthTex;

float flatIn(vec2 s) {
    vec2 m = vec2(0.06);
    vec2 lo = smoothstep(hole.xy - m, hole.xy, s);
    vec2 hi = 1.0 - smoothstep(hole.xy + hole.zw, hole.xy + hole.zw + m, s);
    return holeOn * lo.x * lo.y * hi.x * hi.y;
}

float dep(vec2 s) {
    vec2 t = clamp(view.xy + s * view.zw, vec2(0.0), vec2(1.0));
    return mix(0.4, texture(depthTex, t).r, depthMix * (1.0 - flatIn(s)));
}

void main() {
    vec2 c = aim + (qt_TexCoord0 - aim) / zoom;
    float d = dep(c);
    vec2 u = c + shift * (d - 0.4);
    d = dep(u);
    u = c + shift * (d - 0.4);
    d = dep(u);
    u = c + shift * (d - 0.4);
    u = clamp(u, vec2(0.0015), vec2(0.9985));
    fragColor = texture(source, u) * qt_Opacity;
}
