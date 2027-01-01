#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 rect;
    vec4 view;
    vec4 pick;
    vec4 tint;
    float qt_Opacity;
    float keep;
};

layout(binding = 1) uniform sampler2D wall;
layout(binding = 2) uniform sampler2D mask;

void main() {
    vec2 t = view.xy + (rect.xy + qt_TexCoord0 * rect.zw) * view.zw;
    vec2 a = step(vec2(0.0), t) * step(t, vec2(1.0));
    float far = 12.0 * (1.0 - a.x * a.y * dot(texture(mask, t).rgb, pick.rgb));
    float m = keep * (1.0 - smoothstep(0.4, 6.0, far));
    fragColor = vec4(mix(texture(wall, t).rgb, tint.rgb, tint.a), 1.0) * m * qt_Opacity;
}
