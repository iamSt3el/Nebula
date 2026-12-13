.pragma library

var hold = { dark: 0.45, zoom: 1.06, blur: 0.45, drift: 0.03 }

function clamp(x) {
    return x < 0 ? 0 : x > 1 ? 1 : x
}

function seg(t, a, b) {
    return clamp((t - a) / (b - a))
}

function bez(x1, y1, x2, y2) {
    return function (x) {
        if (x <= 0)
            return 0
        if (x >= 1)
            return 1
        let lo = 0, hi = 1, u = x
        for (let i = 0; i < 22; i++) {
            u = (lo + hi) / 2
            const cx = 3 * (1 - u) * (1 - u) * u * x1 + 3 * (1 - u) * u * u * x2 + u * u * u
            if (cx < x)
                lo = u
            else
                hi = u
        }
        return 3 * (1 - u) * (1 - u) * u * y1 + 3 * (1 - u) * u * u * y2 + u * u * u
    }
}

var emph = bez(0.05, 0.7, 0.1, 1)
var std = bez(0.2, 0, 0, 1)

function spring(x) {
    return x <= 0 ? 0 : x >= 1 ? 1 : 1 - Math.exp(-5.2 * x) * Math.cos(8 * x)
}

function lerp(a, b, p) {
    return a + (b - a) * p
}

function duration(soft) {
    return soft ? 1450 : 2300
}

function readRank(x, y, w, h) {
    return clamp(0.75 * y / Math.max(1, h) + 0.25 * x / Math.max(1, w))
}

function scene(t, soft, waiting, lead) {
    const out = { dark: 0, zoom: 1, blur: 0 }
    if (soft)
        return out
    if (lead) {
        out.dark = hold.dark
        out.zoom = hold.zoom
        out.blur = hold.blur
        if (waiting)
            return out
        const e = std(seg(t, 0, 1700))
        out.zoom = lerp(hold.zoom, 1, emph(seg(t, 0, 1700)))
        out.blur = hold.blur * (1 - e)
        out.dark = hold.dark * (1 - e)
        return out
    }
    if (waiting) {
        out.dark = 1
        out.zoom = 1.14
        out.blur = 1
        return out
    }
    const e = std(seg(t, 0, 1700))
    const cover = 1 - std(seg(t, 0, 500))
    out.dark = cover + (1 - cover) * 0.65 * (1 - e)
    out.zoom = lerp(1.14, 1, emph(seg(t, 0, 1700)))
    out.blur = 1 - e
    return out
}

function block(t, soft, waiting, g) {
    if (waiting)
        return { show: false, w: 0, h: 0, lift: 0, co: 0 }
    const s0 = (soft ? 0 : 700) + g.rank * 300
    const p = spring(seg(t, s0, s0 + 780))
    return { show: t >= s0, w: g.len, h: g.thick, lift: (g.thick + g.reach + 14) * (1 - p), co: 1 }
}

function widget(t, soft, waiting, g) {
    if (waiting)
        return { op: 0, w: g.w, h: g.h, r: g.radius, blur: 1 }
    const s0 = (soft ? 150 : 1050) + g.rr * 480
    const p = std(seg(t, s0, s0 + 700))
    return { op: p, w: g.w, h: g.h, r: g.radius, blur: 1 - p }
}
