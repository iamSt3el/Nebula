#version 450

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 grid;
    vec2 poke;
    float press;
    float rise;
    float rattle;
    float seed;
    float relief;
    vec4 wave0;
    vec4 wave1;
    vec4 wave2;
    vec4 wave3;
    vec4 wave4;
    vec4 wave5;
};

layout(binding = 1) uniform sampler2D depth;
layout(binding = 2) uniform sampler2D tone;
layout(binding = 3) uniform sampler2D marks;

float hash(vec2 q) {
    q = fract(q * vec2(123.34, 456.21));
    q += dot(q, q + 45.32);
    return fract(q.x * q.y);
}

float ripple(vec4 w, vec2 c) {
    float r = length(c - w.xy) - w.z;
    return w.w * exp(-r * r * 0.09);
}

void main() {
    vec2 c = floor(qt_TexCoord0 * grid) + 0.5;
    vec2 at = c / grid;

    vec4 m = texture(marks, at);
    float digit = smoothstep(0.35, 0.65, m.r) * m.g / max(m.r, 0.001) / 0.7;
    float disc = max(0.0, m.a - m.r);
    float key = step(0.5, disc) * m.b / max(disc, 0.001) / 0.7;

    float luma = dot(texture(tone, at).rgb, vec3(0.3, 0.59, 0.11));
    float near = mix(luma * 0.8, texture(depth, at).r, relief);
    float h = mix(0.06 + near * 0.5, 0.94, digit);
    h = mix(h, 0.6, key);

    h += 0.3 * (ripple(wave0, c) + ripple(wave1, c) + ripple(wave2, c)
              + ripple(wave3, c) + ripple(wave4, c) + ripple(wave5, c));
    vec2 d = c - poke;
    h -= 0.62 * press * exp(-dot(d, d) * 0.0147);
    h += (hash(c + floor(seed) * 7.31) - 0.5) * 0.7 * rattle;

    fragColor = vec4(clamp(h, 0.02, 1.0) * rise, clamp(digit, 0.0, 1.0), clamp(key, 0.0, 1.0), 1.0);
}
