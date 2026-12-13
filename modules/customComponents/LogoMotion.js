.pragma library

function clamp(v) { return Math.max(0, Math.min(1, v)) }
function seg(p, a, b) { return clamp((p - a) / (b - a)) }
function lerp(a, b, t) { return a + (b - a) * t }
function glerp(a, b, t) { return Math.exp(lerp(Math.log(Math.max(a, 0.001)), Math.log(Math.max(b, 0.001)), t)) }

function bezier(x1, y1, x2, y2, x) {
    if (x <= 0) return 0
    if (x >= 1) return 1
    const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
    const cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
    let t = x
    for (let i = 0; i < 10; i++) {
        const d = (3 * ax * t + 2 * bx) * t + cx
        if (Math.abs(d) < 1e-7) break
        t -= (((ax * t + bx) * t + cx) * t - x) / d
    }
    t = clamp(t)
    return ((ay * t + by) * t + cy) * t
}
function std(x) { return bezier(0.2, 0, 0, 1, x) }
function soft(x) { return bezier(0.4, 0, 0.2, 1, x) }
function emph(x) { return bezier(0.3, 0, 0.1, 1, x) }
function accel(x) { return bezier(0.3, 0, 0.8, 0.15, x) }

function coverSize(w, h) { return Math.hypot(w, h) / 2 / 0.064 * 1.05 }

function blockPlan(raw, W, H) {
    const mid = b => ({ x: b.x + b.w / 2, y: b.y + b.h / 2 })
    const score = b => {
        const c = mid(b)
        const side = b.edge === "left" || b.edge === "right"
        return (b.clock ? 0 : 1e6) + (side ? 400 + Math.abs(c.y - H / 2) : Math.abs(c.x - W / 2))
    }
    let home = null
    for (const b of raw)
        if (!home || score(b) < score(home))
            home = b
    const others = []
    if (home) {
        const hc = mid(home)
        const rest = raw.filter(b => b !== home)
        const far = b => Math.hypot(mid(b).x - hc.x, mid(b).y - hc.y)
        rest.sort((a, b) => far(a) - far(b))
        let merges = 0, exits = 0
        for (const b of rest) {
            if (b.edge === home.edge) {
                others.push(Object.assign({}, b, { merge: true, lag: Math.min(0.06, merges * 0.02),
                                                   tx: hc.x - b.w / 2, ty: hc.y - b.h / 2 }))
                merges++
                continue
            }
            const n = b.edge === "top" ? [0, -1, b.y + b.h + 24] : b.edge === "bottom" ? [0, 1, H - b.y + 24]
                : b.edge === "left" ? [-1, 0, b.x + b.w + 24] : [1, 0, W - b.x + 24]
            others.push(Object.assign({}, b, { merge: false, lag: Math.min(0.08, exits * 0.02),
                                               tx: b.x + n[0] * n[2], ty: b.y + n[1] * n[2] }))
            exits++
        }
    }
    return { home: home, others: others }
}
