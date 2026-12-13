.pragma library
.import "../../utils/Bezier.js" as Bezier

function clamp01(x) { return x < 0 ? 0 : x > 1 ? 1 : x }
function seg(t, a, b) { return clamp01((t - a) / (b - a)) }
function lerp(a, b, k) { return a + (b - a) * k }

function bez(x1, y1, x2, y2) {
    return Bezier.ease(x1, y1, x2, y2)
}

const emph = bez(0.2, 0, 0, 1)
const decel = bez(0.05, 0.7, 0.1, 1)
const fall = bez(0.55, 0, 0.9, 0.55)

function spring(k) { return k >= 1 ? 1 : 1 - Math.exp(-6.5 * k) * Math.cos(10 * k) }

function centred(cx, cy, w, h) { return { x: cx - w / 2, y: cy - h / 2, w: w, h: h } }

function mix(a, b, k) {
    return { x: lerp(a.x, b.x, k), y: lerp(a.y, b.y, k), w: lerp(a.w, b.w, k), h: lerp(a.h, b.h, k) }
}

const durations = { slingshot: 1250, hop: 1500 }

function slingshot(t, o) {
    const s = o.src, W = o.w, H = o.h, u = H / 1080
    const cx = s.x + s.width / 2, dir = cx < W / 2 ? 1 : -1
    const q = decel(seg(t, 0, 170)), g = seg(t, 170, 560), gs = spring(g), e = emph(seg(t, 660, 1250))
    const h0 = s.height * (1 - 0.2 * q), w0 = s.width * (1 + 0.08 * q)
    const cy0 = s.y + s.height - h0 / 2 + 4 * u * q
    const st = Math.sin(Math.PI * clamp01(g * 1.5))
    const band = o.b1 - o.b0
    const ah = Math.min(H * 0.2333, band * 0.7), aw = ah * W / H
    const a = centred(lerp(cx, lerp(cx, W / 2, 0.55), decel(g)), lerp(cy0, (o.b0 + o.b1) / 2, gs),
                      lerp(w0, aw, gs) * (1 - 0.07 * st), lerp(h0, ah, gs) * (1 + 0.16 * st))
    const r = mix(a, { x: 0, y: 0, w: W, h: H }, e)
    r.r = lerp(lerp(17, 28, g) * u, 0, e)
    r.rot = 6 * dir * Math.sin(Math.PI * g) * (1 - g)
    r.over = t < 630
    r.under = t >= 570
    r.dim = 0.32 * seg(t, 470, 660) * (1 - e)
    r.sh = Math.min(1, q * 0.4 + g) * (1 - e)
    r.e = e
    r.z = decel(seg(t, 170, 560))
    return r
}

function hop(t, o) {
    const s = o.src, W = o.w, H = o.h, u = H / 1080
    const cx0 = s.x + s.width / 2, dir = cx0 < W / 2 ? 1 : -1
    const q = decel(seg(t, 0, 120)), h1 = seg(t, 120, 480), sq = Math.sin(Math.PI * seg(t, 480, 600))
    const h2 = seg(t, 600, 900), fk = fall(seg(t, 900, 1380)), bn = Math.sin(Math.PI * seg(t, 1380, 1500))
    const sh0 = s.height * (1 - 0.16 * q), sw0 = s.width * (1 + 0.06 * q), cy0 = s.y + s.height - sh0 / 2
    const band = o.b1 - o.b0
    const pw = W * 0.121, ph = pw * H / W
    const ah = Math.min(H * 0.2185, band * 0.6), aw = ah * W / H
    const px = lerp(cx0, W / 2, 0.4), edge = o.b1
    let w = lerp(sw0, pw, decel(h1)), h = lerp(sh0, ph, decel(h1))
    let cx = lerp(cx0, px, h1), cy = lerp(cy0, edge - h / 2, h1) - 170 * u * 4 * h1 * (1 - h1)
    w *= 1 + 0.1 * sq
    h *= 1 - 0.24 * sq
    if (t >= 480) cy = edge - h / 2
    if (t >= 600) {
        const k = decel(h2)
        w = lerp(pw, aw, k)
        h = lerp(ph, ah, k)
        cx = lerp(px, W / 2, h2)
        cy = lerp(edge - ph / 2, o.b0 + band * 0.35, k)
    }
    let r = mix(centred(cx, cy, w, h), { x: 0, y: 0, w: W, h: H }, fk)
    if (bn > 0) {
        const z = 1 + 0.022 * bn
        r = centred(W / 2, H / 2, W * z, H * z)
    }
    r.r = lerp(lerp(17, 26, h1) * u, 0, fk)
    r.rot = dir * 9 * Math.sin(Math.PI * h1) - dir * 5 * Math.sin(Math.PI * h2)
    r.over = t < 930
    r.under = t >= 870
    r.dim = 0.3 * h2 * (1 - fk)
    r.sh = (0.4 + 0.6 * Math.max(h1, h2)) * (1 - fk)
    r.e = fk
    r.z = decel(seg(t, 600, 860))
    return r
}

function frame(kind, t, o) {
    return kind === "hop" ? hop(t, o) : slingshot(t, o)
}
