#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 span;
    vec2 grid;
    vec2 lean;
    float fault;
    float night;
    vec4 cClock;
    vec4 cKey;
    vec4 cError;
    vec4 cBoard;
};

layout(binding = 1) uniform sampler2D pins;
layout(binding = 2) uniform sampler2D tone;

const float R = 0.495;
const float TOP = 1.15;

void main() {
    vec2 p = qt_TexCoord0 * span;
    float px = max(fwidth(p.x), 1e-4);
    vec2 v = vec2(abs(lean.x) < 0.001 ? 0.001 : lean.x, abs(lean.y) < 0.001 ? 0.001 : lean.y);
    float vv = dot(v, v);
    float vl = sqrt(vv);

    vec2 from = p - v * TOP;
    vec2 id = floor(from);
    vec2 way = sign(v);
    vec2 hop = abs(1.0 / v);
    vec2 next = (id + max(way, 0.0) - from) / v;

    vec3 sum = vec3(0.0);
    float open = 1.0;

    for (int i = 0; i < 16; i++) {
        vec2 c = id + 0.5;
        vec2 rel = p - c;
        float side = abs(rel.x * v.y - rel.y * v.x) / vl;
        float cover = clamp((R - side) / px + 0.5, 0.0, 1.0);

        if (cover > 0.0) {
            vec4 pin = texture(pins, c / grid);
            float mid = dot(rel, v) / vv;
            float enter = mid + sqrt(max(R * R - side * side, 0.0)) / vl;
            bool wall = pin.r >= enter;
            float h = wall ? enter : pin.r;
            vec2 q = rel - v * h;
            float r = length(q);
            if (wall)
                cover *= step(0.0, enter);
            else
                cover = min(cover, clamp((R - r) / px + 0.5, 0.0, 1.0));

            if (cover > 0.0) {
                vec3 base = texture(tone, c / grid).rgb;
                base = mix(base, cClock.rgb, pin.g);
                base = mix(base, cKey.rgb, pin.b);
                base = mix(base, cError.rgb, fault * max(pin.g, 0.25));
                base *= mix(1.0, 0.8, night * (1.0 - max(pin.g, pin.b)));

                float lit = dot(q, vec2(-0.6, -0.75)) / R;
                vec3 col;
                if (wall) {
                    col = base * mix(0.30, 0.64, clamp(h / max(pin.r, 0.01), 0.0, 1.0)) * (0.95 + 0.25 * lit);
                } else {
                    float shade = 0.0;
                    for (int j = 1; j < 4; j++) {
                        float over = texture(pins, (c - float(j)) / grid).r;
                        shade = max(shade, clamp((over - pin.r) * 3.0 - float(j) * 0.16, 0.0, 1.0));
                    }
                    float glint = 1.0 - smoothstep(0.0, 0.42, length(q / R + vec2(0.34, 0.40)));
                    col = base * (0.90 + 0.26 * lit) * (1.0 - 0.45 * shade) + glint * 0.16;
                }
                sum += col * cover * open;
                open *= 1.0 - cover;
            }
        }

        if (open < 0.01 || min(next.x, next.y) > TOP)
            break;
        if (next.x < next.y) {
            id.x += way.x;
            next.x += hop.x;
        } else {
            id.y += way.y;
            next.y += hop.y;
        }
    }

    if (open > 0.0)
        sum += open * mix(texture(tone, p / grid).rgb * 0.42, cBoard.rgb, 0.35);
    fragColor = vec4(sum, 1.0) * qt_Opacity;
}
