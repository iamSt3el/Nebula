#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 card;
    float radius;
    float dim;
    float shadow;
    vec4 fromView;
    vec4 view;
};

layout(binding = 1) uniform sampler2D fromTex;
layout(binding = 2) uniform sampler2D toTex;

float inside(vec2 t) {
    vec2 e = step(vec2(-0.002), t) * step(t, vec2(1.002));
    return e.x * e.y;
}

float box(vec2 p, vec2 c, vec2 hs, float r) {
    vec2 q = abs(p - c) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 ft = fromView.xy + qt_TexCoord0 * fromView.zw;
    vec3 col = texture(fromTex, ft).rgb * inside(ft) * (1.0 - dim);

    vec2 hs = card.zw * 0.5;
    vec2 c = card.xy + hs;
    float r = min(radius, min(hs.x, hs.y));
    float on = step(1.0, card.z);
    float soft = itemSize.y * 0.06;
    float sd = box(p - vec2(0.0, soft * 0.35), c, hs, r);
    col *= 1.0 - on * shadow * 0.6 * (1.0 - smoothstep(-soft * 0.3, soft, sd));

    vec2 lt = view.xy + ((p - card.xy) / max(card.zw, vec2(1.0))) * view.zw;
    vec3 img = texture(toTex, lt).rgb * inside(lt);
    float a = on * (1.0 - smoothstep(-0.75, 0.75, box(p, c, hs, r)));

    fragColor = vec4(mix(col, img, a), 1.0) * qt_Opacity;
}
