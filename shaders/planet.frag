#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 area;
    vec2 centre;
    float radius;
    float restRadius;
    float roll;
    float spin;
    float ring;
    float unit;
    float clockTime;
    float fault;
    float deskOn;
    vec4 wallMap;
    vec3 sun;
    vec4 cSurface;
    vec4 cLow;
    vec4 cLine;
    vec4 cAir;
    vec4 cGlow;
    vec4 cLight;
    vec4 cError;
};

layout(binding = 1) uniform sampler2D wall;
layout(binding = 2) uniform sampler2D desk;

const float PI = 3.14159265;

mat2 turn(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, s, -s, c);
}

float hash(vec2 q) {
    q = fract(q * vec2(123.34, 456.21));
    q += dot(q, q + 45.32);
    return fract(q.x * q.y);
}

vec2 mirror(vec2 v) {
    return 1.0 - abs(mod(v, 2.0) - 1.0);
}

vec3 wallAt(vec2 s, vec2 gx, vec2 gy) {
    return textureGrad(wall, clamp(wallMap.xy + s * wallMap.zw, vec2(0.0), vec2(1.0)), gx * wallMap.zw, gy * wallMap.zw).rgb;
}

vec3 land(vec2 pos, vec2 gx, vec2 gy) {
    vec2 s = pos / area + 0.5;
    gx /= area;
    gy /= area;
    vec2 m = mirror(s);
    float wrap = smoothstep(0.55, 0.75, roll);
    float bare = max(smoothstep(0.12, 0.5, roll), 1.0 - deskOn);
    vec3 c = vec3(0.0);
    if (bare < 1.0)
        c = textureGrad(desk, m, gx, gy).rgb * (1.0 - bare);
    if (bare > 0.0) {
        vec3 w = vec3(0.0);
        if (wrap < 1.0)
            w = wallAt(m, gx, gy) * (1.0 - wrap);
        if (wrap > 0.0) {
            float x = fract(s.x);
            float seam = smoothstep(0.0, 0.08, x);
            vec3 a = wallAt(vec2(x, m.y), gx, gy) * seam;
            if (seam < 1.0)
                a += wallAt(vec2(1.0 - x, m.y), gx, gy) * (1.0 - seam);
            w += a * wrap;
        }
        c += w * bare;
    }
    return c;
}

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 rel = p - centre;
    float px = max(fwidth(p.x), 1e-4);
    float show = smoothstep(0.3, 1.0, roll);

    vec2 q = rel / radius;
    float r = length(q);
    float z = sqrt(max(0.0, 1.0 - r * r));
    vec3 n = vec3(q, z);

    vec3 m = n;
    m.xy = turn(-0.34 * show) * m.xy;
    float grain = radius * mix(1.0, area.x / (2.0 * PI * restRadius), roll);
    vec2 ball = vec2(atan(m.x, max(m.z, 1e-4)) + spin, asin(clamp(m.y, -1.0, 1.0))) * grain;
    vec2 pos = mix(rel, ball, smoothstep(0.0, 0.1, roll));
    vec2 gx = dFdx(pos);
    vec2 gy = dFdy(pos);

    vec3 col = cSurface.rgb;
    vec3 air = mix(cAir.rgb, cError.rgb, fault);

    if (show > 0.0) {
        col = mix(col, cLow.rgb, smoothstep(1500.0, 200.0, length(rel) / unit));
        vec2 cell = p / (9.0 * unit);
        vec2 id = floor(cell);
        float star = step(0.9972, hash(id));
        float beat = 0.5 + 0.5 * sin(clockTime * 1.3 + hash(id + 3.0) * 40.0);
        float dotted = 1.0 - smoothstep(1.4, 2.6, length(cell - id - 0.5) * 9.0);
        col = mix(col, cLine.rgb, star * (0.35 + 0.45 * beat) * dotted * show);
        float side = max(0.0, dot(normalize(vec3(q, 0.0001)), sun));
        float halo = exp(-(max(r, 1.0) - 1.0) * 7.0);
        col = mix(col, air, halo * (0.16 + 0.6 * side) * show);
    }

    float edge = px / radius * 1.3;
    float inside = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, r);
    if (inside > 0.0) {
        vec3 tx = land(pos, gx, gy);
        if (show > 0.0) {
            float l = dot(tx, vec3(0.3, 0.59, 0.11));
            float d = smoothstep(-0.14, 0.5, dot(n, sun));
            vec3 day = tx * (0.5 + 0.56 * d);
            vec3 night = mix(tx * 0.34, cGlow.rgb * (l * 0.55 + 0.05), 0.5) + cLight.rgb * pow(l, 2.4) * 0.95;
            vec3 lit = mix(night, day, d);
            lit = mix(lit, air, pow(1.0 - z, 2.6) * (0.22 + 0.6 * d));
            tx = mix(tx, lit, show);
        }
        col = mix(col, tx, inside);
    }

    if (ring > 0.0) {
        vec2 e = turn(0.3) * rel;
        float o = length(vec2(e.x, e.y / 0.27)) / radius;
        float w = max(fwidth(o), 1e-5);
        float line = 1.0 - smoothstep(0.6, 1.7, abs(o - 1.5) / w);
        float hid = r < 1.0 && e.y < 0.0 ? 0.0 : 1.0;
        col = mix(col, mix(cLine.rgb, cError.rgb, fault), line * 0.55 * ring * hid);
    }

    col += (hash(p + 0.5) - 0.5) / 255.0 * show;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
