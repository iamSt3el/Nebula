#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 rect;
    vec4 view;
    vec4 pick;
    vec2 aim;
    vec2 shift;
    float qt_Opacity;
    float zoom;
    float depthMix;
    float keep;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D mask;
layout(binding = 3) uniform sampler2D depthTex;

float dep(vec2 s) {
    return mix(0.4, texture(depthTex, clamp(view.xy + s * view.zw, vec2(0.0), vec2(1.0))).r, depthMix);
}

void main() {
    vec4 ink = texture(source, qt_TexCoord0);
    vec2 p = rect.xy + qt_TexCoord0 * rect.zw;
    vec2 c = aim + (p - aim) / zoom;
    vec2 u = c + shift * (dep(c) - 0.4);
    u = c + shift * (dep(u) - 0.4);
    u = c + shift * (dep(u) - 0.4);
    vec2 t = view.xy + u * view.zw;
    vec2 a = step(vec2(0.0), t) * step(t, vec2(1.0));
    float far = 12.0 * (1.0 - a.x * a.y * dot(texture(mask, t).rgb, pick.rgb));
    float gone = keep * (1.0 - smoothstep(7.6, 9.4, far));
    float dim = 0.24 * exp(-max(far - 1.0, 0.0) / 3.2) * smoothstep(1.2, 4.2, far);
    fragColor = (ink * (1.0 - gone) + vec4(0.0, 0.0, 0.0, ink.a * gone * dim)) * qt_Opacity;
}
