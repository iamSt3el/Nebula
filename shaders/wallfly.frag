#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 imageSize;
    float radius;
    float pad;
    float shadow;
    float soft;
    float drop;
};

layout(binding = 1) uniform sampler2D source;

float box(vec2 p, vec2 hs, float r) {
    vec2 q = abs(p) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize - vec2(pad);
    vec2 cs = max(itemSize - vec2(2.0 * pad), vec2(1.0));
    vec2 hs = cs * 0.5;
    float r = min(radius, min(hs.x, hs.y));

    float a = 1.0 - smoothstep(-0.75, 0.75, box(p - hs, hs, r));

    vec2 img = max(imageSize, vec2(1.0));
    float s = max(cs.x / img.x, cs.y / img.y);
    vec2 vis = cs / (img * s);
    vec2 uv = (1.0 - vis) * 0.5 + clamp(p / cs, 0.0, 1.0) * vis;
    vec4 col = texture(source, uv) * a;

    float sd = box(p - hs - vec2(0.0, drop), hs, r);
    float sa = shadow * 0.55 * (1.0 - smoothstep(-soft * 0.5, soft, sd));
    col.a += sa * (1.0 - col.a);

    fragColor = col * qt_Opacity;
}
