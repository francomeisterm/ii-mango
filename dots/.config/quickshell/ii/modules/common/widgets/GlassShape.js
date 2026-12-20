.pragma library
// Continuous ("squircle") corners for glass tiles, macOS Tahoe style. The same formula is in
// shaders/glasstile.frag and in mango's lens (wlr_scene.c scene_blur_lens_squircle, blur.comp
// box_distance): from the nominal radius r and half the shorter side h,
// s = smoothstep(0.5, 1, r / h); the corner reaches e = r * (1.5 - 0.5 * s) along each edge and is
// the superellipse quadrant |x|^n + |y|^n = e^n with n = 3.2 - 1.2 * s. At 45 degrees it sits where
// the circle of radius r does; a capsule (r = h) stays a circle.

function smoothstep(a, b, x) {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
}

function shape(r, halfMin) {
    r = Math.min(r, halfMin);
    if (halfMin <= 0)
        return { extent: 0, exponent: 2 };
    const s = smoothstep(0.5, 1, r / halfMin);
    return { extent: Math.min(r * (1.5 - 0.5 * s), halfMin), exponent: 3.2 - 1.2 * s };
}

// Inset of corner row j (0 = the outermost row), rounded up so the region stays inside the shape
function inset(e, n, j) {
    const dy = e - (j + 0.5);
    if (dy <= 0)
        return 0;
    const u = e * Math.pow(1 - Math.pow(dy / e, n), 1 / n);
    return Math.ceil(e - u - 1e-4);
}

// Integer rectangles covering a w x h box at (x, y) with these corners: corner rows with the same
// inset merged, then the middle band. For a Region's child regions.
function rects(x, y, w, h, r) {
    if (w <= 0 || h <= 0)
        return [];
    const sh = shape(r, Math.min(w, h) / 2);
    const e = Math.round(sh.extent);
    if (e < 1)
        return [{ x: x, y: y, w: w, h: h }];
    const out = [];
    let j = 0;
    while (j < e) {
        const i = inset(e, sh.exponent, j);
        let k = j + 1;
        while (k < e && inset(e, sh.exponent, k) === i)
            k++;
        const rw = w - 2 * i;
        if (rw > 0) {
            out.push({ x: x + i, y: y + j, w: rw, h: k - j });
            out.push({ x: x + i, y: y + h - k, w: rw, h: k - j });
        }
        j = k;
    }
    if (h - 2 * e > 0)
        out.push({ x: x, y: y + e, w: w, h: h - 2 * e });
    return out;
}
