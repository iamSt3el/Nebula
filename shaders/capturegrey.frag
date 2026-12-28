#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 holeRect;
    float holeRadius;
    float greyAmount;
    float greyLight;
    float colourLift;
    float keepStill;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec3 c = texture(source, qt_TexCoord0).rgb;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    vec3 outside = mix(min(c * colourLift, vec3(1.0)), vec3(l * greyLight), greyAmount);

    vec2 p = qt_TexCoord0 * itemSize;
    vec2 halfSize = holeRect.zw * 0.5;
    float r = min(holeRadius, min(halfSize.x, halfSize.y));
    vec2 q = abs(p - holeRect.xy - halfSize) - (halfSize - vec2(r));
    float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
    float inside = (1.0 - smoothstep(-0.5, 0.5, d)) * step(1.0, min(holeRect.z, holeRect.w));

    vec4 cut = vec4(outside * (1.0 - inside), 1.0 - inside);
    vec4 still = vec4(mix(outside, c, inside), 1.0);
    fragColor = mix(cut, still, keepStill) * qt_Opacity;
}
