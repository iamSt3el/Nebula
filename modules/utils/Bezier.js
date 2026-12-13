.pragma library

function at(x1, y1, x2, y2, x) {
    if (x <= 0)
        return 0
    if (x >= 1)
        return 1
    const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
    const cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
    let lo = 0, hi = 1, u = x
    for (let i = 0; i < 22; i++) {
        const v = ((ax * u + bx) * u + cx) * u
        if (Math.abs(v - x) < 1e-5)
            break
        if (v < x)
            lo = u
        else
            hi = u
        u = (lo + hi) / 2
    }
    return ((ay * u + by) * u + cy) * u
}

function ease(x1, y1, x2, y2) {
    return x => at(x1, y1, x2, y2, x)
}
