.pragma library

var styles = ["unroll", "seeds", "focus"]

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

function duration(style, soft) {
    if (style === "seeds")
        return soft ? 1800 : 2250
    if (style === "focus")
        return soft ? 1450 : 2300
    return soft ? 1500 : 2300
}

function angleRank(x, y, w, h) {
    return (Math.atan2(y - h / 2, x - w / 2) + Math.PI) / (2 * Math.PI)
}

function readRank(x, y, w, h) {
    return clamp(0.75 * y / Math.max(1, h) + 0.25 * x / Math.max(1, w))
}

function seedLand(soft, ar) {
    return (soft ? 0 : 380) + ar * 440 + 560
}

function sceneFromHold(style, t, waiting) {
    const out = { dark: hold.dark, zoom: hold.zoom, blur: hold.blur, circle: 1, logo: 0, logoOp: 0 }
    if (waiting)
        return out
    if (style === "focus") {
        const e = std(seg(t, 0, 1700))
        out.zoom = lerp(hold.zoom, 1, emph(seg(t, 0, 1700)))
        out.blur = hold.blur * (1 - e)
        out.dark = hold.dark * (1 - e)
        return out
    }
    const e = std(seg(t, 0, style === "seeds" ? 1000 : 900))
    out.zoom = lerp(hold.zoom, 1, e)
    out.blur = hold.blur * (1 - e)
    out.dark = hold.dark * (1 - (style === "seeds" ? std(seg(t, 200, 1200)) : std(seg(t, 1000, 2000))))
    return out
}

function scene(style, t, soft, waiting, lead) {
    const out = { dark: 0, zoom: 1, blur: 0, circle: 1, logo: 0, logoOp: 0 }
    if (soft)
        return out
    if (lead)
        return sceneFromHold(style, t, waiting)
    if (waiting) {
        out.dark = 1
        out.zoom = style === "focus" ? 1.14 : 1
        out.blur = style === "focus" ? 1 : 0
        out.circle = style === "seeds" ? 0 : 1
        return out
    }
    if (style === "seeds") {
        out.circle = emph(seg(t, 450, 1500))
        out.logo = emph(seg(t, 0, 320))
        out.logoOp = 1 - seg(t, 700, 1100)
    } else if (style === "focus") {
        const e = std(seg(t, 0, 1700))
        const cover = 1 - std(seg(t, 0, 500))
        out.dark = cover + (1 - cover) * 0.65 * (1 - e)
        out.zoom = lerp(1.14, 1, emph(seg(t, 0, 1700)))
        out.blur = 1 - e
    } else {
        const cover = 1 - std(seg(t, 0, 600))
        out.dark = cover + (1 - cover) * 0.45 * (1 - std(seg(t, 1000, 2000)))
    }
    return out
}

function block(style, t, soft, waiting, g) {
    if (waiting)
        return { show: false, w: 0, h: 0, lift: 0, co: 0 }
    if (style === "seeds") {
        const land = seedLand(soft, g.ar)
        const pw = spring(seg(t, land, land + 640))
        const ph = spring(seg(t, land + 70, land + 710))
        return { show: t >= land - 10, w: 9 + (g.len - 9) * pw, h: 9 + (g.thick - 9) * ph, lift: 0,
                 co: seg(t, land + 320, land + 620) }
    }
    if (style === "focus") {
        const s0 = (soft ? 0 : 700) + g.rank * 300
        const p = spring(seg(t, s0, s0 + 780))
        return { show: t >= s0, w: g.len, h: g.thick, lift: (g.thick + g.reach + 14) * (1 - p), co: 1 }
    }
    const s0 = (soft ? 0 : 450) + g.rank * 380
    const th = emph(seg(t, s0 - 110, s0 + 130))
    const p = emph(seg(t, s0, s0 + 540))
    const start = Math.min(g.len, g.thick)
    return { show: th > 0.001, w: start + (g.len - start) * p, h: g.thick * th, lift: 0, co: seg(p, 0.55, 1) }
}

function widget(style, t, soft, waiting, g) {
    if (waiting)
        return { op: 0, w: g.w, h: g.h, r: g.radius, blur: style === "focus" ? 1 : 0 }
    if (style === "seeds") {
        const land = seedLand(soft, g.ar)
        const pw = spring(seg(t, land, land + 640))
        const ph = spring(seg(t, land + 70, land + 710))
        return { op: t >= land - 10 ? 1 : 0, w: 9 + (g.w - 9) * pw, h: 9 + (g.h - 9) * ph,
                 r: lerp(4.5, g.radius, seg(pw, 0, 0.7)), blur: 0 }
    }
    if (style === "focus") {
        const s0 = (soft ? 150 : 1050) + g.rr * 480
        const p = std(seg(t, s0, s0 + 700))
        return { op: p, w: g.w, h: g.h, r: g.radius, blur: 1 - p }
    }
    const s0 = (soft ? 250 : 950) + g.rr * 420
    const pw = emph(seg(t, s0, s0 + 440))
    const ph = emph(seg(t, s0 + 200, s0 + 720))
    return { op: seg(t, s0 - 60, s0 + 40), w: 26 + (g.w - 26) * pw, h: 26 + (g.h - 26) * ph,
             r: lerp(13, g.radius, ph), blur: 0 }
}

function seeds(t, soft, targets, w, h) {
    const out = []
    const cx = w / 2, cy = h / 2
    for (const g of targets) {
        const land = seedLand(soft, g.ar)
        const launch = land - 560
        if (t < launch || t >= land + 60)
            continue
        const q = std(seg(t, launch, land))
        const dx = g.cx - cx, dy = g.cy - cy
        const px = cx + dx / 2 - dy * 0.22, py = cy + dy / 2 + dx * 0.22
        out.push({
            x: (1 - q) * (1 - q) * cx + 2 * (1 - q) * q * px + q * q * g.cx,
            y: (1 - q) * (1 - q) * cy + 2 * (1 - q) * q * py + q * q * g.cy,
            s: 9 * seg(t, launch, launch + 120),
            op: 1 - seg(t, land, land + 60)
        })
    }
    return out
}
