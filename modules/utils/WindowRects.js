.pragma library

function workspaceIds(mon, withSpecial) {
    const ids = []
    const active = mon?.activeWorkspace?.id ?? 0
    if (active !== 0)
        ids.push(active)
    const special = withSpecial ? (mon?.lastIpcObject?.specialWorkspace?.id ?? 0) : 0
    if (special !== 0)
        ids.push(special)
    return ids
}

function onMonitor(toplevels, mon, width, height, wsIds, minW, minH) {
    const out = []
    if (!mon)
        return out
    for (const tl of toplevels) {
        const g = tl?.lastIpcObject
        if (!g || !g.at || !g.size || g.hidden === true || g.mapped === false)
            continue
        const ws = tl.workspace?.id ?? g.workspace?.id ?? 0
        if (wsIds.indexOf(ws) < 0)
            continue
        const x = g.at[0] - mon.x
        const y = g.at[1] - mon.y
        const x0 = Math.max(0, x)
        const y0 = Math.max(0, y)
        const w = Math.min(width, x + g.size[0]) - x0
        const h = Math.min(height, y + g.size[1]) - y0
        if (w <= 0 || h <= 0 || w < minW || h < minH)
            continue
        out.push({ toplevel: tl, ipc: g, x: x0, y: y0, w: w, h: h })
    }
    return out
}
