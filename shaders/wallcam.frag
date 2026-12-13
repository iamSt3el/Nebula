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
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D depthTex;

float dep(vec2 s) {
    vec2 t = clamp(view.xy + s * view.zw, vec2(0.0), vec2(1.0));
    return mix(0.4, texture(depthTex, t).r, depthMix);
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
