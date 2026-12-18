import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.components.Bar

Item {
    id: root

    property var surfaces: []
    property var field: null
    property var hidden: ({})
    property real shapeIn: 1

    property var ghosts: []
    property int count: 0
    property var oldPlates: []
    property var units: []
    property var fresh: []
    property var oldStrips: []
    property var newStrips: []
    property var keptStrips: []
    property var oldFrame: null
    property var idle: []
    property var poses: null
    property int plateCount: 0
    property real clock: 0
    property int phase: 0
    property int ticks: 0
    property int found: -1
    property real endAt: 0
    property bool handed: false
    property bool lifting: false
    property bool pendingLaunch: false
    property var extras: []
    property var early: []
    property bool extrasOut: false
    property bool earlyOut: false
    property real liftK: 0
    property bool counted: false
    readonly property int liftMs: 700
    readonly property real liftPx: 10

    readonly property int flyMs: Math.max(1, Math.round(520 * Math.min(1, M3Motion.speed)))
    readonly property int staggerMs: 8
    readonly property int findMs: 160
    readonly property int holdMs: M3Motion.effectsDuration("fast")
    readonly property int handMs: 140
    readonly property int tuckMs: 240
    readonly property int splitMs: 120
    readonly property int stripMs: 220
    readonly property real tuckPx: 24
    readonly property real partPad: 6
    readonly property var flyEase: root.bezier([0.4, 0, 0.15, 1])
    readonly property var inEase: root.bezier([0.2, 0, 0, 1])
    readonly property var outEase: root.bezier([0.3, 0, 1, 1])
    readonly property var growEase: root.bezier([0.05, 0.7, 0.1, 1])

    function bezier(c) {
        const at = (u, a, b) => {
            const v = 1 - u
            return 3 * v * v * u * a + 3 * v * u * u * b + u * u * u
        }
        return t => {
            if (t <= 0)
                return 0
            if (t >= 1)
                return 1
            let lo = 0, hi = 1, u = 0.5
            for (let i = 0; i < 24; i++) {
                u = (lo + hi) / 2
                if (at(u, c[0], c[2]) < t)
                    lo = u
                else
                    hi = u
            }
            return at(u, c[1], c[3])
        }
    }

    function unit(v) {
        return Math.max(0, Math.min(1, v))
    }

    function mix(a, b, k) {
        return a + (b - a) * k
    }

    function surfaceOf(item) {
        for (let p = item; p; p = p.parent)
            if (p.blockItems !== undefined)
                return p
        return null
    }

    function rowOf(item, surf) {
        let p = item
        while (p && p.parent !== surf)
            p = p.parent
        return p
    }

    function liveBlocks() {
        const out = []
        for (const s of root.surfaces) {
            if (!s || !s.visible)
                continue
            for (const b of s.blockItems ?? [])
                if (b && b.parent && !b.leaving && b.flightItems)
                    out.push({ surf: s, block: b })
        }
        return out
    }

    function geom(e) {
        const surf = root.surfaceOf(e.slot)
        if (!surf || !surf.visible)
            return null
        const row = root.rowOf(e.slot, surf)
        const crop = e.slot.mapToItem(surf, 0, 0, e.slot.width, e.slot.height)
        const c = e.slot.mapToItem(root, e.slot.width / 2, e.slot.height / 2)
        const p0 = surf.mapToItem(root, 0, 0)
        const px = surf.mapToItem(root, 1, 0)
        const py = surf.mapToItem(root, 0, 1)
        const ax = px.x - p0.x, ay = px.y - p0.y
        const m = ax * (py.y - p0.y) - ay * (py.x - p0.x) < 0
        const lift = root.outward(surf.edge, -root.liftPx)
        let ca = 0
        if (e.item) {
            const q0 = e.item.mapToItem(root, 0, 0)
            const qx = e.item.mapToItem(root, 1, 0)
            ca = Math.atan2(qx.y - q0.y, qx.x - q0.x) * 180 / Math.PI
        }
        return {
            surf: surf, crop: crop, cx: c.x, cy: c.y, w: crop.width, h: crop.height,
            ca: ca, horiz: surf.edge === "top" || surf.edge === "bottom",
            lx: lift.x, ly: lift.y,
            a: Math.atan2(ay, m ? -ax : ax) * 180 / Math.PI, m: m,
            o: row ? row.opacity : 1
        }
    }

    function outward(edge, d) {
        return edge === "top" ? Qt.point(0, -d) : edge === "bottom" ? Qt.point(0, d)
            : edge === "left" ? Qt.point(-d, 0) : edge === "right" ? Qt.point(d, 0) : Qt.point(0, 0)
    }

    function matchShape(r, shapes) {
        let best = null
        let off = 8
        for (const s of shapes) {
            const d = Math.abs(s.x - r.x) + Math.abs(s.y - r.y) + Math.abs(s.x + s.w - r.x - r.width) + Math.abs(s.y + s.h - r.y - r.height)
            if (d < off) {
                off = d
                best = s
            }
        }
        return best
    }

    function plateOf(surf, b, shapes) {
        const horiz = surf.edge === "top" || surf.edge === "bottom"
        const r = b.mapToItem(root, 0, 0, b.width, b.barH)
        const s = b.isPill ? root.matchShape(r, shapes) : null
        const w = s ? s.w : r.width, h = s ? s.h : r.height
        const row = b.parent && b.parent.parent ? b.parent.parent.opacity : 1
        const lift = root.outward(surf.edge, -root.liftPx)
        return {
            block: b, surf: surf, shape: s, pill: b.isPill, horiz: horiz,
            cx: (s ? s.x : r.x) + w / 2, cy: (s ? s.y : r.y) + h / 2,
            len: horiz ? w : h, thick: horiz ? h : w, ang: horiz ? 0 : 90,
            rad: s ? s.r ?? Math.max(s.rtl, s.rtr, s.rbl, s.rbr) : b.pillRadius,
            o: (1 - (s ? s.clear ?? 0 : 0)) * row * b.opacity,
            lean: s ? horiz ? s.slantX ?? 0 : -(s.slantY ?? 0) : 0,
            tint: s ? s.tint ?? 0 : 0, rgb: s ? s.tintRgb ?? 0 : 0,
            lx: lift.x, ly: lift.y
        }
    }

    function partOf(plate, geoms, whole) {
        if (whole || !geoms.length)
            return plate
        let lo = Infinity, hi = -Infinity
        for (const g of geoms) {
            const at = plate.horiz ? g.cx - plate.cx : g.cy - plate.cy
            lo = Math.min(lo, at - g.w / 2)
            hi = Math.max(hi, at + g.w / 2)
        }
        lo = Math.max(-plate.len / 2, lo - root.partPad)
        hi = Math.min(plate.len / 2, hi + root.partPad)
        const mid = (lo + hi) / 2
        return Object.assign({}, plate, {
            cx: plate.cx + (plate.horiz ? mid : 0), cy: plate.cy + (plate.horiz ? 0 : mid), len: Math.max(1, hi - lo)
        })
    }

    function spotOf(g, p) {
        const dx = g.cx - p.cx, dy = g.cy - p.cy
        return p.horiz ? { u: dx, v: dy } : { u: dy, v: -dx }
    }

    function stripsOf(shapes, plates) {
        const taken = plates.filter(p => p.shape).map(p => p.shape)
        return shapes.filter(s => taken.indexOf(s) < 0).map(s => {
            const wide = s.w >= s.h
            const edge = wide && s.y < 1 ? "top" : wide && s.y + s.h > root.height - 1 ? "bottom"
                : s.x < 1 ? "left" : s.x + s.w > root.width - 1 ? "right"
                : wide ? (s.y + s.h / 2 < root.height / 2 ? "top" : "bottom") : (s.x + s.w / 2 < root.width / 2 ? "left" : "right")
            const depth = edge === "top" ? s.y + s.h : edge === "bottom" ? root.height - s.y : edge === "left" ? s.x + s.w : root.width - s.x
            return { s: s, edge: edge, depth: depth + 24 }
        })
    }

    function sameStrip(a, b) {
        return a.edge === b.edge && Math.abs(a.s.x - b.s.x) + Math.abs(a.s.y - b.s.y) + Math.abs(a.s.w - b.s.w) + Math.abs(a.s.h - b.s.h) < 8
    }

    function slid(strip, k) {
        if (k <= 0)
            return strip.s
        const d = root.outward(strip.edge, strip.depth * k)
        return Object.assign({}, strip.s, { x: strip.s.x + d.x, y: strip.s.y + d.y })
    }

    function blendFrame(a, b, k) {
        if (!a || !b || (!a.on && !b.on))
            return b ?? { on: 0 }
        const out = { on: 1 }
        for (const key of ["top", "right", "bottom", "left", "tl", "tr", "bl", "br"])
            out[key] = root.mix(a.on ? a[key] : 0, b.on ? b[key] : 0, k)
        return out
    }

    function stop() {
        frames.running = false
        failsafe.stop()
        root.pendingLaunch = false
        root.extras = []
        root.early = []
        root.earlyOut = false
        root.phase = 0
        root.count = 0
        root.plateCount = 0
        root.poses = null
        root.ghosts = []
        root.oldPlates = []
        root.units = []
        root.fresh = []
        root.oldStrips = []
        root.newStrips = []
        root.keptStrips = []
        root.hidden = ({})
        root.shapeIn = 1
        root.found = -1
        root.handed = false
        root.lifting = false
        root.extrasOut = false
        root.liftK = 0
        if (root.field)
            root.field.release()
        if (root.counted) {
            root.counted = false
            ServiceLayouts.flights = Math.max(0, ServiceLayouts.flights - 1)
        }
    }

    function capture() {
        root.stop()
        const patch = ServiceLayouts._patch
        if (!ServiceLayouts.animate || !root.visible || !root.field
            || (patch && (!patch.bar || ServiceLayouts.same(SettingsConfig.bar, patch.bar))))
            return
        const list = []
        const plates = []
        const shapes = root.field.real
        for (const e of root.liveBlocks()) {
            const plate = root.plateOf(e.surf, e.block, shapes)
            let n = 0
            for (const it of e.block.flightItems()) {
                const g = root.geom(it)
                if (!g || g.o < 0.05 || e.block.opacity < 0.05 || g.w < 1 || g.h < 1 || it.slot.opacity < 0.05)
                    continue
                list.push({ id: it.id, from: g, plate: plates.length, live: null, target: null, unit: -1, mode: "", start: -1, landed: false })
                n++
            }
            if (n > 0 || (plate.o > 0.05 && plate.shape)) {
                plate.items = n
                plates.push(plate)
            }
        }
        if (!list.length)
            return
        root.ghosts = list
        root.count = list.length
        root.oldPlates = plates
        root.plateCount = plates.length + 32
        root.oldStrips = root.stripsOf(shapes, plates)
        root.oldFrame = root.field.frameGoal
        root.phase = 1
        root.ticks = 0
        root.clock = 0
        root.counted = true
        ServiceLayouts.flights++
        ServiceLayouts.hold()
        frames.running = true
        failsafe.restart()
    }

    function captured() {
        const h = {}
        for (const e of root.ghosts)
            h[e.id] = true
        root.hidden = h
        root.shapeIn = 0
        root.field.take(root.oldStrips.map(s => s.s), root.oldFrame)
        root.lifting = true
        root.ticks = 0
        root.phase = 2
        failsafe.restart()
    }

    function launch() {
        if (root.phase === 1 || root.phase === 2) {
            root.pendingLaunch = true
            return
        }
        if (root.phase !== 3)
            return
        root.clock = 0
        root.ticks = 0
        root.found = -1
        root.phase = 4
        failsafe.restart()
    }

    function hideNew() {
        const ids = new Set(root.ghosts.map(e => e.id))
        const h = Object.assign({}, root.hidden)
        const out = root.extras.slice()
        for (const b of root.liveBlocks()) {
            for (const e of b.block.flightItems()) {
                if (ids.has(e.id) || h[e.id] || (root.earlyOut && root.early.indexOf(e.id) >= 0))
                    continue
                h[e.id] = true
                out.push(e.id)
            }
        }
        if (out.length === root.extras.length)
            return
        root.hidden = h
        root.extras = out
    }

    function reveal(id) {
        if (!root.hidden[id])
            return
        const h = Object.assign({}, root.hidden)
        delete h[id]
        root.hidden = h
    }

    function land(e) {
        e.landed = true
        root.reveal(e.id)
    }

    function targets() {
        const out = {}
        let n = 0
        for (const e of root.liveBlocks()) {
            for (const it of e.block.flightItems()) {
                if (out[it.id])
                    continue
                out[it.id] = { surf: e.surf, block: e.block, slot: it.slot, item: it.item }
                n++
            }
        }
        return { map: out, n: n }
    }

    function plan(map) {
        const units = []
        for (const e of root.ghosts) {
            e.target = map[e.id] ?? null
            if (!e.target) {
                e.mode = "fade"
                e.start = 0
                continue
            }
            let i = units.findIndex(u => u.plate === e.plate && u.block === e.target.block)
            if (i < 0) {
                i = units.length
                units.push({ plate: e.plate, block: e.target.block, surf: e.target.surf, list: [], start: 0, to: null })
            }
            e.mode = "fly"
            units[i].list.push(e)
        }
        const shapes = root.field.real
        const fresh = []
        const plates = []
        for (const e of root.liveBlocks()) {
            const plate = root.plateOf(e.surf, e.block, shapes)
            plates.push(plate)
            const mine = units.filter(u => u.block === e.block)
            const shown = e.block.flightItems().length
            for (const u of mine)
                u.whole = u.list.length === shown
            if (plate.pill && !mine.some(u => u.whole))
                fresh.push({ block: e.block, surf: e.surf, part: mine.length > 0, to: plate })
        }
        for (const u of units) {
            const old = root.oldPlates[u.plate]
            u.from = root.partOf(old, u.list.map(e => e.from), u.list.length === old.items)
            u.out = u.list.length === old.items
            for (const e of u.list)
                e.spot = root.spotOf(e.from, u.from)
            root.aim(u, shapes)
            u.key = u.to ? u.to.cx + u.to.cy : 0
        }
        units.sort((a, b) => a.key - b.key)
        units.forEach((u, i) => {
            u.start = i * root.staggerMs
            for (const e of u.list)
                e.unit = i
        })
        root.units = units
        root.fresh = fresh
        const strips = root.stripsOf(shapes, plates)
        root.keptStrips = root.oldStrips.filter(o => strips.some(s => root.sameStrip(o, s)))
        root.newStrips = strips.filter(s => !root.keptStrips.some(o => root.sameStrip(o, s)))
        root.early = []
        for (const f of fresh)
            if (!f.part)
                for (const it of f.block.flightItems())
                    root.early.push(it.id)
        for (const u of units)
            for (const e of u.list)
                e.swap = !!e.live && (Math.abs(e.live.w - e.from.w) > 6 || Math.abs(e.live.h - e.from.h) > 10)
        root.oldPlates.forEach((p, i) => {
            const mine = units.filter(u => u.plate === i)
            p.fate = !mine.length ? "gone" : mine.length === 1 && mine[0].out ? "flown" : "split"
        })
        root.endAt = (units.length ? (units.length - 1) * root.staggerMs : 0) + root.flyMs
        root.plateCount = Math.max(root.plateCount, root.oldPlates.length + units.length + fresh.length)
        root.hideNew()
    }

    function aim(u, shapes) {
        if (!u.block || !u.block.parent || u.block.leaving)
            return
        const geoms = []
        for (const e of u.list) {
            const g = e.target && e.target.slot && e.target.slot.parent ? root.geom(e.target) : null
            if (g)
                e.live = g
            if (e.live)
                geoms.push(e.live)
        }
        if (geoms.length)
            u.to = root.partOf(root.plateOf(u.surf, u.block, shapes), geoms, u.whole)
    }

    function path(a, b, k) {
        const mx = (a.cx + b.cx) / 2, my = (a.cy + b.cy) / 2
        const d = Math.hypot(b.cx - a.cx, b.cy - a.cy)
        const bend = 0.24 * root.unit((d - 60) / 240)
        const qx = mx + (root.width / 2 - mx) * bend, qy = my + (root.height / 2 - my) * bend
        const v = 1 - k
        return { x: v * v * a.cx + 2 * v * k * qx + k * k * b.cx, y: v * v * a.cy + 2 * v * k * qy + k * k * b.cy }
    }

    function still(p, o, tuck) {
        const back = tuck * root.tuckPx / root.liftPx
        return { cx: p.cx - p.lx * back, cy: p.cy - p.ly * back, len: p.len, thick: p.thick, ang: p.ang, rad: p.rad, o: o,
                 lean: p.lean, tint: p.tint, rgb: p.rgb, lx: p.lx, ly: p.ly, k: 0 }
    }

    function pose(t) {
        const plates = []
        const fly = []
        for (const p of root.oldPlates) {
            if (p.fate === "gone") {
                const q = root.unit(t / root.tuckMs)
                plates.push(q >= 1 ? null : root.still(p, p.o * (1 - root.inEase(q)), root.outEase(q)))
            } else if (p.fate === "split") {
                const q = root.unit(t / root.splitMs)
                plates.push(q >= 1 ? null : root.still(p, p.o * (1 - q), 0))
            } else {
                plates.push(null)
            }
        }
        for (const u of root.units) {
            const a = u.from, b = u.to ?? u.from
            const k = root.flyEase(root.unit((t - u.start) / root.flyMs))
            const c = root.path(a, b, k)
            const s = { cx: c.x, cy: c.y, len: root.mix(a.len, b.len, k), thick: root.mix(a.thick, b.thick, k), ang: root.mix(a.ang, b.ang, k),
                        rad: root.mix(a.rad, b.rad, k), o: root.mix(a.o, b.o, k), lean: root.mix(a.lean, b.lean, k),
                        tint: k < 0.5 ? a.tint * (1 - 2 * k) : b.tint * (2 * k - 1), rgb: k < 0.5 ? a.rgb : b.rgb,
                        lx: a.lx, ly: a.ly, k: k, b: b }
            fly.push(s)
            plates.push(s)
        }
        for (const f of root.fresh) {
            const p = f.to
            const t0 = root.endAt * (f.part ? 0.8 : 0.52)
            const q = root.unit((t - t0) / (root.endAt - t0))
            if (q <= 0) {
                plates.push(null)
                continue
            }
            const s = root.still(p, p.o * root.unit(f.part ? q : q * 2.2), 0)
            s.len = f.part ? p.len : Math.max(Math.min(p.thick, p.len), p.len * root.mix(0.4, 1, root.growEase(q)))
            s.k = 1
            s.under = true
            plates.push(s)
        }
        return { t: t, plates: plates, fly: fly }
    }

    function step(dt) {
        root.ticks++
        if (root.phase === 1) {
            if (root.ticks >= 2)
                root.captured()
            return
        }
        if (root.phase === 2) {
            if (root.ticks >= 2) {
                root.phase = 3
                failsafe.restart()
                ServiceLayouts.release()
                if (root.pendingLaunch) {
                    root.pendingLaunch = false
                    root.launch()
                }
            }
            return
        }
        if (root.phase !== 4 || root.ticks === 1)
            return
        if (!root.extrasOut)
            root.hideNew()
        if (!root.poses) {
            const now = root.targets()
            root.clock += Math.min(dt, 0.05) * 1000
            const all = root.ghosts.every(e => now.map[e.id])
            if (!all && now.n !== root.found && root.clock < root.findMs) {
                root.found = now.n
                return
            }
            root.lifting = false
            root.plan(now.map)
            root.clock = 0
            root.poses = root.pose(0)
            return
        }
        root.clock += Math.min(dt, 0.05) * 1000
        const t = root.clock
        const shapes = root.field.real
        if (!root.handed) {
            for (const u of root.units)
                root.aim(u, shapes)
            for (const f of root.fresh)
                if (f.block && f.block.parent && !f.block.leaving)
                    f.to = root.plateOf(f.surf, f.block, shapes)
            root.shapeIn = root.inEase(root.unit((t - root.endAt * 0.45) / (root.endAt * 0.2)))
            const strips = []
            for (const s of root.oldStrips) {
                const k = root.keptStrips.indexOf(s) >= 0 ? 0 : root.outEase(root.unit(t / root.stripMs))
                if (k < 1)
                    strips.push(root.slid(s, k))
            }
            for (const s of root.newStrips) {
                const k = 1 - root.growEase(root.unit((t - root.endAt * 0.45) / (root.endAt * 0.5)))
                if (k < 1)
                    strips.push(root.slid(s, k))
            }
            root.field.take(strips.length ? strips : root.idle,
                            root.blendFrame(root.oldFrame, root.field.frameGoal, root.inEase(root.unit(t / root.endAt))))
        }
        if (!root.earlyOut && t >= root.endAt * 0.6) {
            root.earlyOut = true
            for (const id of root.early)
                root.reveal(id)
        }
        if (!root.extrasOut && t >= root.endAt - 120) {
            root.extrasOut = true
            for (const id of root.extras)
                root.reveal(id)
            root.extras = []
        }
        for (const e of root.ghosts) {
            if (e.landed)
                continue
            if (e.mode === "fade") {
                if (t >= root.tuckMs)
                    root.land(e)
                continue
            }
            const a = t - root.units[e.unit].start - root.flyMs
            if (a >= (e.swap ? -root.flyMs * 0.2 : 0))
                root.reveal(e.id)
            if (a >= root.holdMs + root.handMs)
                root.land(e)
        }
        if (!root.handed && t >= root.endAt) {
            root.handed = true
            root.shapeIn = 1
            root.field.release()
        }
        root.poses = root.pose(t)
        if (root.handed && !root.extras.length && root.ghosts.every(e => e.landed))
            root.stop()
    }

    function stateOf(i, poses) {
        const e = root.ghosts[i]
        if (!e)
            return null
        const f = e.from
        if (!poses)
            return { cx: f.cx, cy: f.cy, w: f.w, h: f.h, a: f.a, m: f.m, o: 1, k: 0, r: 0 }
        if (e.landed)
            return null
        if (e.mode === "fade") {
            const p = root.unit(poses.t / root.tuckMs)
            const back = root.outEase(p) * root.tuckPx / root.liftPx
            return { cx: f.cx - f.lx * back, cy: f.cy - f.ly * back, w: f.w, h: f.h, a: f.a, m: f.m, o: 1 - root.inEase(p), k: 0, r: 0 }
        }
        const u = root.units[e.unit]
        const s = poses.fly[e.unit]
        const to = e.live ?? f
        const end = e.live ? root.spotOf(e.live, s.b) : e.spot
        const k = s.k
        const a = poses.t - u.start - root.flyMs
        const out = e.swap ? root.unit((a + root.flyMs * 0.2) / (root.flyMs * 0.25))
            : a <= root.holdMs ? 0 : root.outEase(root.unit((a - root.holdMs) / root.handMs))
        const du = root.mix(e.spot.u, end.u, k), dv = root.mix(e.spot.v, end.v, k)
        const g = s.ang * Math.PI / 180
        let turn = ((to.ca - f.ca) % 360 + 540) % 360 - 180
        if (Math.abs(turn) < 1 && f.w > f.h * 1.6 && to.horiz !== f.horiz)
            turn = f.horiz ? 90 : -90
        return {
            cx: s.cx + du * Math.cos(g) - dv * Math.sin(g), cy: s.cy + du * Math.sin(g) + dv * Math.cos(g),
            w: f.w, h: f.h, a: f.a, m: f.m, o: root.unit(1 + (to.o - 1) * k) * (1 - out), k: k, r: turn * k
        }
    }

    function plateState(i, poses) {
        if (root.phase < 2 || root.handed)
            return null
        if (poses)
            return poses.plates[i] ?? null
        const p = root.oldPlates[i]
        return p ? root.still(p, p.o, 0) : null
    }

    function plateColor(s) {
        if (!s.tint)
            return Colors.surface
        const base = root.surfaceTone
        return Qt.rgba(root.mix(base.r, ((s.rgb >> 16) & 255) / 255, s.tint), root.mix(base.g, ((s.rgb >> 8) & 255) / 255, s.tint),
                       root.mix(base.b, (s.rgb & 255) / 255, s.tint), 1)
    }

    property color surfaceTone: Colors.surface

    Connections {
        target: ServiceLayouts
        function onCapture() { root.capture() }
        function onApplied() { root.launch() }
    }

    Timer {
        id: failsafe
        interval: 3000
        onTriggered: {
            if (root.phase > 0 && root.phase < 3)
                ServiceLayouts.release()
            root.stop()
        }
    }

    FrameAnimation {
        id: frames
        running: false
        onTriggered: root.step(frameTime)
    }

    Repeater {
        model: root.plateCount

        delegate: Item {
            id: plate

            required property int index
            readonly property var st: root.plateState(plate.index, root.poses)
            readonly property var base: root.oldPlates[plate.index] ?? null

            visible: plate.st !== null && plate.st.o > 0.004
            x: plate.st ? plate.st.cx : 0
            y: plate.st ? plate.st.cy : 0
            opacity: plate.st ? plate.st.o : 0

            z: plate.st && plate.st.under ? -1 : plate.index * 2

            FlightRise {
                toX: plate.base ? plate.base.lx : 0
                toY: plate.base ? plate.base.ly : 0
                duration: root.liftMs
                running: root.lifting

                Item {
                    x: plate.st && !plate.base ? plate.st.lx * root.liftK * (1 - plate.st.k) : 0
                    y: plate.st && !plate.base ? plate.st.ly * root.liftK * (1 - plate.st.k) : 0
                    rotation: plate.st ? plate.st.ang : 0

                    Item {
                        id: pill
                        width: plate.st ? plate.st.len : 0
                        height: plate.st ? plate.st.thick : 0
                        x: -pill.width / 2
                        y: -pill.height / 2
                        transform: Matrix4x4 {
                            readonly property real lean: plate.st ? plate.st.lean : 0
                            matrix: Qt.matrix4x4(1, -lean, 0, lean * pill.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }

                        RectangularShadow {
                            anchors.fill: parent
                            visible: BarLayout.shadowAlpha > 0
                            radius: body.radius
                            blur: BarLayout.shadowReach
                            spread: 0
                            color: Qt.alpha(BarLayout.shadowTone, BarLayout.shadowAlpha)
                        }

                        Rectangle {
                            id: body
                            anchors.fill: parent
                            radius: plate.st ? Math.min(plate.st.rad, pill.width / 2, pill.height / 2) : 0
                            color: plate.st ? root.plateColor(plate.st) : "transparent"
                            border.width: KindleMode.outlines ? KindleMode.edge : 0
                            border.color: Colors.outline
                        }
                    }
                }
            }
        }
    }

    Repeater {
        model: root.count

        delegate: Item {
            id: ghost

            required property int index
            readonly property var entry: root.ghosts[ghost.index] ?? null
            readonly property var st: root.stateOf(ghost.index, root.poses)

            visible: ghost.st !== null && ghost.st.o > 0.01
            x: ghost.st ? ghost.st.cx : 0
            y: ghost.st ? ghost.st.cy : 0
            opacity: ghost.st ? ghost.st.o : 0

            z: ghost.st && ghost.entry.unit >= 0 ? (root.oldPlates.length + ghost.entry.unit) * 2 + 1 : 999

            FlightRise {
                id: lift
                toX: ghost.entry ? ghost.entry.from.lx : 0
                toY: ghost.entry ? ghost.entry.from.ly : 0
                duration: root.liftMs
                running: root.lifting
                onXChanged: lift.share()
                onYChanged: lift.share()

                function share() {
                    if (ghost.index === 0)
                        root.liftK = lift.toX !== 0 ? lift.x / lift.toX : lift.toY !== 0 ? lift.y / lift.toY : 0
                }

                Item {
                    x: ghost.st ? -lift.x * ghost.st.k : 0
                    y: ghost.st ? -lift.y * ghost.st.k : 0
                    rotation: ghost.st ? ghost.st.r : 0

                    Item {
                        id: art
                        x: -art.width / 2
                        y: -art.height / 2
                        width: ghost.st ? ghost.st.w : 0
                        height: ghost.st ? ghost.st.h : 0
                        rotation: ghost.st ? ghost.st.a : 0
                        transform: Scale {
                            origin.x: art.width / 2
                            xScale: ghost.st && ghost.st.m ? -1 : 1
                        }

                        ShaderEffectSource {
                            anchors.fill: parent
                            live: false
                            hideSource: false
                            sourceItem: ghost.entry ? ghost.entry.from.surf : null
                            sourceRect: ghost.entry ? ghost.entry.from.crop : Qt.rect(0, 0, 0, 0)
                            smooth: true
                        }
                    }
                }
            }
        }
    }
}
