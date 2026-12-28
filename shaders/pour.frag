#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 area;
    vec4 host;
    vec4 body;
    vec4 join;
    vec4 axis;
    vec4 fill;
    vec4 drop;
    vec4 dropR;
    vec4 dropMore;
    vec4 shade;
    vec4 plateTone;
    vec4 bodyTone;
    vec4 levelTone;
    vec4 cardTone;
    vec4 edgeTone;
    vec4 shadeTone;
};
layout(binding = 1) uniform sampler2D field;

const float cells = 128.0;
const float span = 3.2;

float cell(vec2 c) {
    vec4 t = texture(field, (c + 0.5) / cells);
    return dot(t.rg, vec2(65280.0, 255.0)) / 65535.0 * 4.0 - 2.0;
}

float outline(vec2 q) {
    vec2 u = (q / span + 0.5) * cells - 0.5;
    vec2 c = clamp(u, vec2(0.0), vec2(cells - 1.001));
    vec2 i = floor(c);
    vec2 f = c - i;
    float d = mix(mix(cell(i), cell(i + vec2(1.0, 0.0)), f.x),
                  mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0, 1.0)), f.x), f.y);
    return d + length(u - c) / cells * span;
}

float box(vec2 q, vec2 h, vec4 rr) {
    float r = q.x < 0.0 ? (q.y < 0.0 ? rr.x : rr.z) : (q.y < 0.0 ? rr.y : rr.w);
    r = min(r, min(h.x, h.y));
    vec2 e = abs(q) - h + r;
    return min(max(e.x, e.y), 0.0) + length(max(e, vec2(0.0))) - r;
}

float unite(float a, float b, float k) {
    if (k < 0.01)
        return min(a, b);
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float hostAt(vec2 p) {
    vec2 q = p - host.xy;
    float t = dot(q, axis.xy);
    if (t > 0.0)
        q -= axis.xy * (t - t / (1.0 + max(host.w, -0.4)));
    return outline(q / host.z) * host.z;
}

float veil(float d, float dO) {
    float s = 1.0 - smoothstep(0.0, 1.0, clamp(dO / shade.x, 0.0, 1.0));
    float a = s * s * shade.y;
    if (shade.w > 0.0) {
        float k = 1.0 - smoothstep(0.0, 2.5 + 0.25 * shade.z, mix(d, dO, 0.3));
        a = 1.0 - (1.0 - a) * (1.0 - k * k * shade.w);
    }
    return a;
}

float plateVeil(float d) {
    return min(1.0, shade.y * 1.6) / (1.0 + exp(1.7 * (d / (0.245 * shade.x) + 0.4)));
}

float bodyAt(vec2 p) {
    return box(p - body.xy, body.zw, vec4(join.x));
}

float together(vec2 p, float dS, float dB) {
    if (join.w < 0.5)
        return dS;
    float m = unite(dS, dB, join.y);
    if (join.z > 0.05) {
        float reach = max(0.0, dot(body.xy - host.xy, axis.xy) - dot(body.zw, abs(axis.xy)) + 6.0);
        vec2 h = abs(axis.xy) * abs(reach) * 0.5 + abs(axis.yx) * join.z;
        float neck = box(p - host.xy - axis.xy * reach * 0.5, h, vec4(1.0)) + join.y * 0.6 * (1.0 - clamp(join.z / (host.z * 0.52), 0.0, 1.0));
        m = min(m, unite(m, neck, join.y * 0.6));
    }
    return min(m, dS);
}

void main() {
    vec2 p = area.xy + qt_TexCoord0 * area.zw;
    float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), 1.0e-3);

    float dS = hostAt(p);
    float dB = join.w > 0.5 ? bodyAt(p) : 1.0e4;
    float m = together(p, dS, dB);
    float mO = m;
    float sO = dS;
    float bO = dB;
    if (shade.x > 0.0 && shade.z > 0.0) {
        vec2 o = p - axis.xy * shade.z;
        sO = hostAt(o);
        bO = join.w > 0.5 ? bodyAt(o) : 1.0e4;
        mO = together(o, sO, bO);
    }

    float w = clamp(length(vec2(dFdx(m), dFdy(m))), 1.0e-4, 1.0);
    float a = clamp(0.5 - m / w, 0.0, 1.0);

    vec3 c = mix(bodyTone.rgb, plateTone.rgb, clamp(0.5 + (dB - dS) / 12.0, 0.0, 1.0));
    float bleed = clamp(join.y / 10.0, 0.0, 1.0);
    float inside = mix(clamp(0.5 - dS / px, 0.0, 1.0), 1.0 - smoothstep(-3.0, 9.0, dS), bleed * fill.w);
    vec2 q = p - host.xy;
    float line = fill.x + fill.y * q.x;
    float past = axis.z - dot(q, axis.xy);
    float level = clamp((p.y - line) / px + 0.5, 0.0, 1.0) * clamp(0.5 - past / px, 0.0, 1.0);
    c = mix(c, levelTone.rgb, inside * level * fill.z);

    if (dropMore.z > 0.0) {
        float pool = max(max(dS, line - p.y), past) + (1.0 - fill.z) * 14.0;
        float f = max(unite(box(p - drop.xy, drop.zw, dropR), pool, dropMore.x), m);
        float fw = clamp(length(vec2(dFdx(f), dFdy(f))), px * 0.5, px * 2.0);
        c = mix(c, mix(levelTone.rgb, cardTone.rgb, dropMore.y), clamp(0.5 - f / fw, 0.0, 1.0) * dropMore.z);
    }

    vec4 col = vec4(c * a, a);
    float edgeW = axis.w;
    if (edgeW > 0.0) {
        float line2 = (1.0 - smoothstep(edgeW - 0.5 * w, edgeW + 0.5 * w, m)) * edgeTone.a;
        col += vec4(edgeTone.rgb * line2, line2) * (1.0 - col.a);
    }
    if (shade.x > 0.0 && col.a < 1.0) {
        float under = veil(dB, bO);
        float sa = mix(max(plateVeil(sO), under), veil(m, mO), bleed);
        sa = clamp((sa - under) / max(1.0 - under, 0.01), 0.0, 1.0);
        col += vec4(shadeTone.rgb * sa, sa) * (1.0 - col.a);
    }
    fragColor = col * qt_Opacity;
}
