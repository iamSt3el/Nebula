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
function decel(x) { return bezier(0.05, 0.7, 0.1, 1, x) }
function even(x) { return bezier(0.45, 0, 0.35, 1, x) }
function speed(curve, x) { return (curve(Math.min(1, x + 0.01)) - curve(Math.max(0, x - 0.01))) / 0.02 }

const ms = { grow: 1700, spin: 1400, turn: 760, signal: 1500, done: 2600, recolour: 1300, collapse: 1300 }

const poses = {
    grow: function (p) {
        const c = decel(seg(p, 0, 0.3))
        return { rot: -210 * (1 - decel(p)), core: c, gap: lerp(11, 17, c), bar: decel(seg(p, 0.1, 0.5)), arm: decel(seg(p, 0.26, 1)) }
    },
    spin: function (p) {
        const v = clamp(speed(even, p) / 2.1)
        return { rot: 180 * even(p), span: 1 + 0.32 * v, w1: 10 - 4.5 * v, core: 1 - 0.14 * v }
    },
    turn: function (p) {
        const v = clamp(speed(decel, p) / 5) * seg(p, 0, 0.06)
        return { rot: 180 * decel(p), span: 1 + 0.3 * v, hold: 1 - std(seg(p, 0, 0.35)) + std(seg(p, 0.5, 1)) }
    },
    signal: function (p) {
        const b = decel(seg(p, 0, 0.16)) * (1 - std(seg(p, 0.16, 0.5)))
        const head = 1.5 * even(seg(p, 0.08, 0.78))
        return { core: 1 + 0.32 * b, gap: 17 + 3.4 * b, from: head - 0.42, to: head, fly: seg(p, 0.6, 1) }
    },
    done: function (p) {
        const k = std(seg(p, 0, 0.32)) - std(seg(p, 0.74, 1))
        const b = std(seg(p, 0.04, 0.28)) - std(seg(p, 0.8, 1))
        const m = std(seg(p, 0.2, 0.34)) - std(seg(p, 0.76, 0.92))
        return { rot: 180 * std(seg(p, 0, 0.4)), span: lerp(1, 1.731, k), w0: lerp(16, 10, k), bar: 1 - b, gap: lerp(17, 9, b), core: 1 - m, tick: std(seg(p, 0.3, 0.5)) - accel(seg(p, 0.68, 0.78)) }
    },
    recolour: function (p) {
        return { from: 0, to: p < 1 ? bezier(0.35, 0, 0.2, 1, seg(p, 0.06, 0.95)) : 0, fresh: decel(seg(p, 0, 0.3)) }
    },
    collapse: function (p) {
        const r = accel(seg(p, 0, 0.8))
        return { rot: 400 * r, arm: 1 - accel(seg(p, 0, 0.58)), bar: 1 - accel(seg(p, 0.36, 0.74)), core: (1 + 0.25 * std(seg(p, 0.5, 0.76))) * (1 - std(seg(p, 0.76, 1))) }
    }
}

function pose(motion, p, swell) {
    const z = Object.assign({ rot: 0, core: 1, gap: 17, bar: 1, arm: 1, span: 1, w0: 16, w1: 10, hold: 1, from: 0, to: 0, fly: 0, tick: 0, fresh: 1 },
                            poses[motion] ? poses[motion](p) : {})
    const h = swell * z.hold
    z.core *= 1 + 0.3 * h
    z.gap += 3.3 * h
    z.span -= 0.16 * h
    return z
}

function armPoint(z, side, u) {
    const a = (217 - 104 * z.span * u) * Math.PI / 180
    return [50 + side * 37 * Math.cos(a), 50 + side * 37 * Math.sin(a)]
}

function outline(points) {
    return "M" + points.map(p => p[0].toFixed(2) + " " + p[1].toFixed(2)).join("L") + "Z"
}

function cap(at, r, dir) {
    const out = []
    for (let i = 1; i < 12; i++) {
        const t = dir - Math.PI / 2 + Math.PI * i / 12
        out.push([at[0] + Math.cos(t) * r, at[1] + Math.sin(t) * r])
    }
    return out
}

function ribbon(points, widths) {
    const n = points.length, left = [], right = [], dir = []
    for (let i = 0; i < n; i++) {
        const a = points[Math.max(0, i - 1)], b = points[Math.min(n - 1, i + 1)]
        const t = Math.atan2(b[1] - a[1], b[0] - a[0])
        const s = Math.sin(t) * widths[i] / 2, c = Math.cos(t) * widths[i] / 2
        dir.push(t)
        left.push([points[i][0] + s, points[i][1] - c])
        right.unshift([points[i][0] - s, points[i][1] + c])
    }
    return outline(left.concat(cap(points[n - 1], widths[n - 1] / 2, dir[n - 1]), right, cap(points[0], widths[0] / 2, dir[0] + Math.PI)))
}

function armPath(z, side, u0, u1) {
    if (u1 - u0 < 0.004)
        return ""
    const n = Math.max(6, Math.ceil(44 * (u1 - u0) * z.span)), points = [], widths = []
    for (let i = 0; i <= n; i++) {
        const u = lerp(u0, u1, i / n)
        points.push(armPoint(z, side, u))
        widths.push(lerp(z.w0, z.w1, u))
    }
    return ribbon(points, widths)
}

function barPath(z, side, t0, t1) {
    if (t1 - t0 < 0.03)
        return ""
    const joint = armPoint(z, side, 0), d = Math.atan2(joint[1] - 50, joint[0] - 50)
    const half = 8 * Math.min(1, t1 * 3), near = lerp(z.gap, 37, t0), far = lerp(z.gap, 37, t1)
    const at = s => [50 + Math.cos(d) * s, 50 + Math.sin(d) * s]
    if (t0 > 0)
        return ribbon([at(near), at(far)], [half * 2, half * 2])
    const points = [], spread = Math.asin(half / Math.max(z.gap, half + 0.01))
    for (let i = 0; i <= 10; i++) {
        const a = d + lerp(spread, -spread, i / 10)
        points.push([50 + Math.cos(a) * z.gap, 50 + Math.sin(a) * z.gap])
    }
    for (let i = 0; i <= 12; i++) {
        const a = d - Math.PI / 2 + Math.PI * i / 12
        points.push([at(far)[0] + Math.cos(a) * half, at(far)[1] + Math.sin(a) * half])
    }
    return outline(points)
}

function body(z) {
    return [barPath(z, 1, 0, z.bar), barPath(z, -1, 0, z.bar), armPath(z, 1, 0, z.arm), armPath(z, -1, 0, z.arm)]
}

function light(z) {
    const a = clamp(z.from), b = clamp(z.to), joint = 0.36
    if (b - a <= 0)
        return ["", "", "", ""]
    const b0 = clamp(a / joint), b1 = clamp(b / joint), a0 = clamp((a - joint) / (1 - joint)), a1 = clamp((b - joint) / (1 - joint))
    return [barPath(z, 1, b0, b1), barPath(z, -1, b0, b1), armPath(z, 1, a0, a1), armPath(z, -1, a0, a1)]
}

function spark(z, side) {
    const tip = armPoint(z, 1, 1), t = 51 * Math.PI / 180, far = 3 + 15 * decel(z.fly)
    return { x: 50 + side * (tip[0] - 50 + Math.cos(t) * far), y: 50 + side * (tip[1] - 50 + Math.sin(t) * far), r: 4.6 * (1 - 0.55 * z.fly) }
}

function tick(t) {
    const first = 16.26, along = t * 47.75
    if (along < 0.5)
        return ""
    const a = Math.min(1, along / first), b = clamp((along - first) / 31.49)
    return "M34 51.5L" + (34 + 11.5 * a).toFixed(2) + " " + (51.5 + 11.5 * a).toFixed(2)
        + (b > 0 ? "L" + (45.5 + 21.5 * b).toFixed(2) + " " + (63 - 23 * b).toFixed(2) : "")
}
