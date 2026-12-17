#version 440
// Liquid glass: rounded-rect SDF -> curved bezel -> Snell refraction -> blur + dispersion -> rim light.
// Build: /usr/lib/qt6/bin/qsb --qt6 -o liquidglass.frag.qsb liquidglass.frag
// Uses techniques also found in liquidglass.frag from MacShell (https://github.com/0-ss/MacShell),
// Copyright (c) 2026 Rickky, MIT licence: licenses/MIT-MacShell.txt

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // glass + pad on every side, px
    vec2 srcSize;      // size of the backdrop, px (same units)
    vec2 srcOffset;    // top-left of this item inside the backdrop, px
    vec4 tint;         // rgb = tint colour, a = amount (straight in QML, premultiplied by Qt)
    float pad;
    float radius;
    float bezel;       // width of the curved edge
    float refraction;  // how far the edge bends the backdrop
    float dispersion;  // colour fringing
    float blurPx;
    float texScale;    // texture px per item px
    float saturation;
    float rim;         // edge highlight strength
    float shadow;
    float legibility;  // 0..1: pulls brightness toward the tint's, keeps the backdrop's colour
    float edgeClear;   // 0..1: how much of tint, legibility and blur is removed at the curved edge
    float edgeRange;   // brightness range kept at the rim: 0.35 = calm, 0.6 = default, 10 = unlimited
    float openClear;   // 0..1: how much of tint, legibility and blur is removed away from text
    float haloRadius;  // px around text and icons that keep the full legibility, tint and blur
    float hasText;     // 1 when textSource holds the glass's content (same rect as the glass)
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D textSource;  // the content drawn on the glass, mipmapped

const int TAPS = 20;

float sdRoundRect(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float noise(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

vec3 tap(vec2 p, float lod) {
    return textureLod(source, clamp((p + srcOffset) / srcSize, 0.001, 0.999), lod).rgb;
}

// How much text or an icon is near p (glass px), 0..1. Ink is what differs from the surface colour
// `ys` (luma): text and icons count, the faint fills of cards and pills (close to the surface) don't.
float textNear(vec2 p, vec2 size, float ys) {
    const vec3 W = vec3(0.2126, 0.7152, 0.0722);
    float lod = 2.0;
    float h = 0.0;
    for (int i = 0; i < 9; ++i) {
        vec2 o = i == 0 ? vec2(0.0) : vec2(cos(float(i) * 0.785398), sin(float(i) * 0.785398)) * haloRadius;
        vec4 c = textureLod(textSource, (p + o) / size, lod);     // premultiplied
        h = max(h, abs(dot(c.rgb, W) - ys * c.a));
    }
    return smoothstep(0.03, 0.12, h);
}

void main() {
    vec2 size = itemSize - 2.0 * pad;
    vec2 hs = size * 0.5;
    vec2 pos = qt_TexCoord0 * itemSize;
    vec2 p = pos - pad - hs;
    float r = min(radius, min(hs.x, hs.y));

    float d = sdRoundRect(p, hs, r);
    float aa = max(fwidth(d), 1e-3);
    float cover = clamp(0.5 - d / aa, 0.0, 1.0);

    float sh = shadow * 0.35 * (1.0 - smoothstep(-4.0, pad, sdRoundRect(p - vec2(0.0, pad * 0.2), hs, r)));
    sh *= 1.0 - smoothstep(pad * 0.6, pad, d);
    if (cover <= 0.0) { fragColor = vec4(0.0, 0.0, 0.0, sh) * qt_Opacity; return; }

    // outward direction of the nearest edge
    vec2 e = vec2(1.0, 0.0);
    vec2 g = vec2(sdRoundRect(p + e.xy, hs, r) - sdRoundRect(p - e.xy, hs, r),
                  sdRoundRect(p + e.yx, hs, r) - sdRoundRect(p - e.yx, hs, r));
    g = length(g) > 1e-4 ? normalize(g) : vec2(0.0);

    // circular bezel: flat in the middle, steep at the rim
    float bz = min(bezel, min(hs.x, hs.y));
    float inside = max(-d, 0.0);
    float u = 1.0 - clamp(inside / bz, 0.0, 1.0);
    float slope = min(u * u / sqrt(max(1.0 - u * u, 0.02)), 4.0);
    vec3 n = normalize(vec3(g * slope, 1.0));
    vec3 ray = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / 1.5);
    vec2 bend = ray.xy / max(-ray.z, 0.2) * refraction;

    // Away from text the glass is clearer (openClear): text keeps the full legibility, tint and
    // blur in a halo around it, like the vibrancy behind macOS text
    vec3 surf = tint.rgb / max(tint.a, 1e-3);
    float ysurf = dot(surf, vec3(0.2126, 0.7152, 0.0722));
    float open = hasText > 0.5 ? openClear * (1.0 - textNear(p + hs, size, ysurf)) : 0.0;

    // golden-angle blur on pre-filtered mips, rotated per pixel so no ghost copies show up
    float rot = noise(gl_FragCoord.xy) * 6.2831853;
    float blurR = max(blurPx * mix(1.0, 0.5 * (1.0 - edgeClear * 0.6), u) * (1.0 - 0.6 * open), 0.01);
    float lod = clamp(log2(max(blurR * texScale * 0.6, 1.0)), 0.0, 6.0);
    vec3 col = vec3(0.0);
    float sum = 0.0;
    for (int i = 0; i < TAPS; ++i) {
        float f = (float(i) + 0.5) / float(TAPS);
        float a = float(i) * 2.39996323 + rot;
        vec2 o = vec2(cos(a), sin(a)) * sqrt(f) * blurR;
        float w = exp(-2.0 * f);
        col += w * vec3(tap(pos + o + bend * (1.0 + dispersion), lod).r,
                        tap(pos + o + bend, lod).g,
                        tap(pos + o + bend * (1.0 - dispersion), lod).b);
        sum += w;
    }
    col /= sum;

    // vibrancy + tint (Qt hands the colour over premultiplied)
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(luma), col, saturation);
    float edge = edgeClear * smoothstep(0.15, 0.95, u);             // 0 in the middle, edgeClear at the rim
    float leg = legibility * (1.0 - open);
    if (leg > 0.0 || edgeClear > 0.0) {
        const vec3 W = vec3(0.2126, 0.7152, 0.0722);
        float y = dot(col, W), ys = dot(surf, W);
        float d = y - ys;
        float soft = ys + d * edgeRange / (edgeRange + abs(d));     // rim: near-surface tones stay, extremes are tamed
        float y2 = mix(mix(y, ys, leg), soft, edge);
        vec3 chroma = (col - y) * mix(1.0, 0.35, leg * (1.0 - edge));
        vec3 lim = mix(y2 / max(-chroma, vec3(1e-5)), (1.0 - y2) / max(chroma, vec3(1e-5)), step(0.0, chroma));
        col = y2 + chroma * clamp(min(lim.r, min(lim.g, lim.b)), 0.0, 1.0);   // exact gamut limit, y2 holds
    }
    float ta = tint.a * (1.0 - edge) * (1.0 - open);
    col = col * (1.0 - ta) + surf * ta;

    // light from the top-left, weaker bounce on the opposite edge
    float facing = dot(g, normalize(vec2(-0.6, -0.8)));
    float lit = 0.25 + pow(max(facing, 0.0), 1.5) + 0.6 * pow(max(-facing, 0.0), 2.0);
    float line = exp(-inside / 1.1);
    float glow = exp(-inside / (bz * 0.45)) * 0.18;
    col += (line + glow) * lit * rim * (0.35 + 0.65 * clamp(col * 1.4 + 0.2, 0.0, 1.0));

    col += (noise(gl_FragCoord.yx + 7.0) - 0.5) / 255.0;   // dither against banding
    col = clamp(col, 0.0, 1.0);

    float alpha = cover + sh * (1.0 - cover);
    fragColor = vec4(col * cover, alpha) * qt_Opacity;
}
