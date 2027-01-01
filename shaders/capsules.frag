#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float side;
    vec2 hourEnd;
    vec2 minuteEnd;
    float hourRadius;
    float minuteRadius;
    float gap;
    vec4 hourColor;
    vec4 minuteColor;
};

float capsule(vec2 p, vec2 end, float r) {
    float t = clamp(dot(p, end) / max(dot(end, end), 0.0001), 0.0, 1.0);
    return length(p - end * t) - r;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side;
    float h = capsule(p, hourEnd, hourRadius);
    float m = max(capsule(p, minuteEnd, minuteRadius), gap - h);
    float ha = 1.0 - smoothstep(-0.7, 0.7, h);
    float ma = 1.0 - smoothstep(-0.7, 0.7, m);
    vec4 hc = vec4(hourColor.rgb * hourColor.a, hourColor.a) * ha;
    vec4 mc = vec4(minuteColor.rgb * minuteColor.a, minuteColor.a) * ma;
    fragColor = (hc + mc * (1.0 - hc.a)) * qt_Opacity;
}
