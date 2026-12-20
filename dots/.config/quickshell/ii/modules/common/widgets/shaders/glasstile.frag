#version 440
// Everything on top of the compositor's live lens: tint, rim light, pointer glint, dark hairline.
// It never samples the backdrop, so it needs no capture.
// Build: /usr/lib/qt6/bin/qsb --qt6 -o glasstile.frag.qsb glasstile.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;    // body + 2 * pad
    vec2 pointer;     // in item px
    vec4 tint;        // premultiplied by Qt
    float pad;
    float radius;
    float rim;        // rim light strength
    float glint;      // 0..1, pointer light
    float press;      // 0..1
    float hairline;   // dark outer line, keeps the edge visible on white
    float shadow;
};
// Rounded box with continuous corners (GlassShape.js, same as mango's lens): each corner is a
// superellipse quadrant reaching e along the edges, exponent n (2 = circle). Lp distance, close to
// the true distance near the edge.
float sd(vec2 p, vec2 b, float e, float n) {
    vec2 d = abs(p) - b + e;
    vec2 m = max(d, 0.0);
    float c = n <= 2.001 ? length(m) : pow(max(pow(m.x, n) + pow(m.y, n), 1e-20), 1.0 / n);
    return c + min(max(d.x, d.y), 0.0) - e;
}
void main() {
    vec2 pos = qt_TexCoord0 * itemSize;
    vec2 hs = itemSize * 0.5 - pad;
    vec2 p = pos - itemSize * 0.5;
    float hm = min(hs.x, hs.y);
    float rr = min(radius, hm);
    float s = smoothstep(0.5, 1.0, rr / max(hm, 1e-3));
    float r = min(rr * (1.5 - 0.5 * s), hm);   // corner extent
    float n = 3.2 - 1.2 * s;                    // corner exponent
    float d = sd(p, hs, r, n);
    float aa = max(fwidth(d), 1e-3);
    float cover = clamp(0.5 - d / aa, 0.0, 1.0);
    vec2 g = vec2(sd(p + vec2(1, 0), hs, r, n) - sd(p - vec2(1, 0), hs, r, n), sd(p + vec2(0, 1), hs, r, n) - sd(p - vec2(0, 1), hs, r, n));
    g = length(g) > 1e-4 ? normalize(g) : vec2(0.0);
    float inside = max(-d, 0.0);

    float top = pow(max(dot(g, normalize(vec2(-0.55, -0.83))), 0.0), 1.4);
    float bottom = pow(max(dot(g, normalize(vec2(0.55, 0.83))), 0.0), 2.0);
    float line = exp(-pow(inside / 1.15, 2.0));
    float glow = exp(-inside / 5.0);
    float light = line * (0.22 + 0.78 * top + 0.5 * bottom) + glow * 0.22 * (top + 0.5 * bottom);

    float pd = distance(pos, pointer);
    float spot = exp(-pd * pd / (2.0 * 46.0 * 46.0)) * glint;
    light += spot * (line * 0.9 + glow * 0.30 + 0.07 + 0.10 * press);

    vec4 c = tint;
    float a = clamp(light * rim, 0.0, 1.0);
    c = vec4(a) + c * (1.0 - a);             // white light over the tint
    c *= cover;

    float out_ = max(d, 0.0);
    float sh = (hairline * exp(-out_ / 0.8) + shadow * 0.22 * exp(-max(sd(p - vec2(0, 3), hs, r, n), 0.0) / 6.0)) * (1.0 - cover);
    sh *= 1.0 - smoothstep(pad * 0.6, pad, out_);
    fragColor = (c + vec4(0, 0, 0, sh)) * qt_Opacity;
}
