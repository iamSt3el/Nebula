import QtQuick
import Quickshell
import Nebula
import qs.modules.utils
import qs.modules.settings

Item {
    id: pour

    property Item block: null
    property Item meter: null
    property var meters: []
    property bool live: false
    property bool rise: false
    property bool wet: false
    property real ux: 0
    property var from: pour.closed
    property var card: null
    property Item cardItem: null

    readonly property var closed: ({ near: 0, far: 0, wide: 0, hold: 0, stretch: 0, text: 0, pour: 0, drain: 0, slosh: 0, level: 1 })
    readonly property var opened: ({ near: 1, far: 1, wide: 1, hold: 0, stretch: 0, text: 1, pour: 1, drain: 1, slosh: 0, level: pour.wet ? 1 : 0 })
    readonly property real size: pour.meter ? pour.meter.width : 1
    readonly property real level: pour.meter ? pour.meter.shown : 0
    readonly property var pose: pour.poseAt(pour.from, pour.rise, pour.ux)

    readonly property Item cover: pour.live && pour.wet && pour.pose.pour < 0.9995 ? pour.cardItem : null
    property Item covered: null
    onCoverChanged: {
        if (pour.covered && pour.covered.poured !== undefined)
            pour.covered.poured = false
        pour.covered = pour.cover
        if (pour.covered && pour.covered.poured !== undefined)
            pour.covered.poured = true
    }

    onMetersChanged: Qt.callLater(pour.primeAll)

    function primeAll() {
        for (const m of pour.meters)
            if (m)
                field.prime(m.poly, m.angle)
    }

    function seg(u, a, b) {
        return Math.max(0, Math.min(1, (u - a) / (b - a)))
    }

    function mix(a, b, t) {
        return a + (b - a) * t
    }

    function soft(x) {
        return pour.block.bezAt(0.3, 0, 0.1, 1, x)
    }

    function poseAt(f, up, ux) {
        if (!pour.block)
            return f
        const u = Math.min(1, ux)
        const pull = up ? 0.55 : 0.47
        const o = { slosh: 0 }
        if (up) {
            const e = pour.block.emph(u)
            o.near = pour.mix(f.near, 1, pour.soft(pour.seg(u, 0.02, 0.4)))
            o.far = pour.mix(f.far, 1, e)
            o.wide = pour.mix(f.wide, 1, (e + pour.soft(u)) / 2)
            o.hold = u < 0.6 ? 1 : 1 - pour.soft(pour.seg(u, 0.6, 0.86))
            o.text = pour.mix(f.text, 1, pour.soft(pour.seg(u, 0.5, 0.84)))
            o.pour = pour.mix(f.pour, 1, pour.block.emph(pour.seg(u, 0.08, 0.86)))
            o.drain = pour.mix(f.drain, 1, pour.soft(pour.seg(u, 0.22, 0.72)))
            o.level = pour.wet ? 1 : f.level * (1 - pour.seg(u, 0, 0.24))
            o.stretch = ux < 0.72 ? pour.mix(f.stretch, pull, pour.soft(pour.seg(ux, 0.03, 0.34)))
                : pull * Math.exp(-8 * (ux - 0.72)) * Math.cos(13 * (ux - 0.72))
            return o
        }
        const back = 1 - pour.soft(u)
        o.near = f.near * (1 - pour.soft(pour.seg(u, 0.42, 1)))
        o.far = f.far * back
        o.wide = f.wide * back
        o.hold = pour.mix(f.hold, 1, pour.soft(pour.seg(u, 0.1, 0.42)))
        o.text = f.text * (1 - Math.min(1, u / 0.15))
        o.pour = f.pour * (1 - pour.soft(pour.seg(u, 0, 0.92)))
        o.drain = f.drain * (1 - pour.block.emph(pour.seg(u, 0, 0.7)))
        o.level = pour.wet ? 1 : pour.mix(f.level, 1, pour.seg(u, 0.45, 1))
        o.stretch = ux < 0.9 ? pour.mix(f.stretch, pull, pour.soft(pour.seg(ux, 0.12, 0.5)))
            : pull * Math.exp(-3.8 * (ux - 0.9)) * Math.cos(6.5 * (ux - 0.9))
        o.slosh = pour.wet && ux > 0.6 ? 0.55 * Math.exp(-3.4 * (ux - 0.6)) * Math.sin(9 * (ux - 0.6)) : 0
        return o
    }

    NumberAnimation {
        id: clock
        target: pour
        property: "ux"
        from: 0
        easing.type: Easing.Linear
        onFinished: pour.drop()
    }

    function drop() {
        clock.stop()
        pour.live = false
        pour.card = null
        pour.cardItem = null
    }

    function go(up) {
        const b = pour.block
        const m = b ? b.pourMeter : null
        if (!m || !b.morphFloat || b.gooFrom || b.plateW <= 0) {
            pour.drop()
            return
        }
        const still = pour.live && pour.meter === m
        const start = still ? pour.pose : null
        clock.stop()
        pour.meter = m
        if (!still)
            pour.wet = pour.level > 0.03
        field.shape = m.poly
        field.angle = m.angle
        pour.from = start ?? (up ? pour.closed : pour.opened)
        pour.rise = up
        pour.ux = 0
        pour.findCard()
        if (!up && !pour.card)
            pour.wet = false
        const tail = up ? 1.6 : 2.6
        clock.to = tail
        clock.duration = Math.max(1, Math.round(tail * (up ? M3Motion.morph.openDuration : M3Motion.morph.closeDuration)))
        pour.live = true
        clock.start()
    }

    onUxChanged: {
        if (!pour.live)
            return
        pour.findCard()
        if (pour.rise && pour.wet && !pour.card && pour.ux > 0.16)
            pour.wet = false
    }

    function under(item, anc) {
        for (let q = item; q; q = q.parent)
            if (q === anc)
                return true
        return false
    }

    function findCard() {
        const b = pour.block
        if (!pour.rise && pour.card && b.shownKind === "")
            return
        if (!pour.cardItem) {
            const page = b.itemOf(b.shownKind !== "" ? b.shownKind : b.lastKind)
            const tag = page ? GlobalStates.heroTags.find(t => t.target && t.key === "pour" && t.item && t.item.visible
                && pour.under(t.item, page)) : null
            pour.cardItem = tag ? tag.item : null
        }
        const c = pour.cardItem
        if (!c || c.width < 40 || c.height < 20)
            return
        const r = b.mapFromItem(c, 0, 0, c.width, c.height)
        const near = b.far ? b.barH - r.y - r.height : r.y
        pour.card = { x: r.x, w: r.width, near: near, far: near + r.height, color: Colors.primaryContainer,
                      radii: [c.topLeftRadius ?? c.radius, c.topRightRadius ?? c.radius, c.bottomLeftRadius ?? c.radius, c.bottomRightRadius ?? c.radius] }
    }

    readonly property var frame: {
        const b = pour.block
        const p = pour.pose
        const s = pour.size
        const inset = s / 2 - Math.max(2, Math.min(0.342, 0.47 * field.core) * s)
        const w0 = s - 2 * inset
        const cx = b ? b.plateX + b.plateW / 2 : 0
        if (!b)
            return { x: 0, y: 0, w: 0, h: 0, r: 0, k: 0 }
        const n0 = b.barH / 2 - s / 2 + inset
        const f0 = b.barH / 2 + s / 2 - inset
        const fy = b.barH + b.floatGap
        const near = pour.mix(n0, fy, p.near)
        const far = Math.max(near + 2, pour.mix(f0, fy + b.gooH, p.far))
        return { x: pour.mix(cx - w0 / 2, b.gooX, p.wide), y: near, w: pour.mix(w0, b.gooW, p.wide), h: far - near,
                 r: pour.mix(w0 / 2, b.panelCorner, p.far), k: Math.min(22 * p.hold, 0.9 * Math.max(0, near - n0)), moved: Math.max(0, near - n0) }
    }

    readonly property var scene: {
        const b = pour.block
        const v = (x, y, z, w) => Qt.vector4d(x, y, z, w)
        const none = v(0, 0, 0, 0)
        if (!pour.live || !b)
            return { area: v(0, 0, 1, 1), host: v(0, 0, 1, 0), body: none, join: none, axis: v(0, 1, -900, 0), fill: none, drop: none, dropR: none, dropMore: none }
        const p = pour.pose
        const g = pour.frame
        const s = pour.size
        const o = pour.mapFromItem(b, 0, 0)
        const spot = (x, n, w, f) => {
            const y = b.far ? b.barH - f : n
            return b.vertical ? { x: o.x + y, y: o.y + x, w: f - n, h: w } : { x: o.x + x, y: o.y + y, w: w, h: f - n }
        }
        const boxOf = r => v(r.x + r.w / 2, r.y + r.h / 2, r.w / 2, r.h / 2)
        const cx = b.plateX + b.plateW / 2
        const n0 = (b.barH - s) / 2
        const host = spot(cx - s / 2, n0, s, n0 + s)
        const hx = host.x + s / 2
        const hy = host.y + s / 2
        const sign = b.far ? -1 : 1
        const lv = pour.level
        const line = hy + s / 2 * (field.foot - (field.foot - field.crest) * lv)
        const body = spot(g.x, g.y, g.w, g.y + g.h)
        const rest = spot(b.gooX, b.barH + b.floatGap, b.gooW, b.barH + b.floatGap + b.gooH)
        const pad = Math.ceil(BarLayout.shadowReach + BarLayout.shadowLift) + 30
        const x0 = Math.floor(Math.min(host.x, rest.x)) - pad
        const y0 = Math.floor(Math.min(host.y, rest.y)) - pad
        const x1 = Math.ceil(Math.max(host.x + s, rest.x + rest.w)) + pad
        const y1 = Math.ceil(Math.max(host.y + s, rest.y + rest.h)) + pad
        const out = {
            area: v(x0, y0, x1 - x0, y1 - y0),
            host: v(hx, hy, s / 2, p.stretch),
            body: boxOf(body),
            join: v(g.r, g.k, s * 0.26 * pour.seg(p.hold, 0.45, 0.7) * pour.seg(g.moved, 4, 24), p.near > 0.0005 || p.far > 0.0005 ? 1 : 0),
            axis: v(b.vertical ? sign : 0, b.vertical ? 0 : sign, -900, KindleMode.outlines ? KindleMode.edge : 0),
            fill: v(line, p.slosh, p.level, 1),
            drop: none, dropR: none, dropMore: none
        }
        const c = pour.card
        if (!pour.wet || !c || p.pour < 0.0005)
            return out
        const rising = !b.vertical && b.far
        const from = rising ? n0 + 2 : n0 + s * 0.5 - 4
        const upto = rising ? Math.max(from + 2, n0 + s * lv - 2) : from + 8
        const cut = pour.mix(n0 - 3, c.near, p.drain)
        const near = Math.max(cut, Math.min(n0 + 13, Math.max(from, upto - 6)))
        const far = Math.max(near + 2, pour.mix(upto, c.far, p.pour))
        const start = b.vertical ? cx + s / 2 * (1 - lv) : cx
        const grip = 1 - pour.soft(pour.seg(p.drain, 0.45, 1))
        const x0c = pour.mix(start - 6, c.x, p.pour)
        const x1c = pour.mix(start + 6, c.x + c.w, p.pour)
        const x = Math.min(x0c, pour.mix(x0c, start - 6, grip))
        const w = Math.max(x1c, pour.mix(x1c, start + 6, grip)) - x
        const rr = c.radii.map(q => pour.mix(9, q, pour.seg(p.pour, 0.3, 1)))
        out.axis = v(out.axis.x, out.axis.y, cut - b.barH / 2, out.axis.w)
        out.fill = v(line, p.slosh, p.level * (1 - pour.seg(p.drain, 0.55, 0.8)), 1 - pour.seg(p.drain, 0.2, 0.45))
        out.drop = boxOf(spot(x, near, w, far))
        out.dropR = v(rr[0], rr[1], rr[2], rr[3])
        out.dropMore = v(Math.min(14 * (1 - p.drain), 0.9 * Math.max(0, far - upto)), p.pour, 1, 0)
        return out
    }

    ShapeField { id: field }

    ShaderEffect {
        visible: pour.live
        x: pour.scene.area.x
        y: pour.scene.area.y
        width: pour.scene.area.z
        height: pour.scene.area.w
        property Item field: field
        readonly property vector4d area: pour.scene.area
        readonly property vector4d host: pour.scene.host
        readonly property vector4d body: pour.scene.body
        readonly property vector4d join: pour.scene.join
        readonly property vector4d axis: pour.scene.axis
        readonly property vector4d fill: pour.scene.fill
        readonly property vector4d drop: pour.scene.drop
        readonly property vector4d dropR: pour.scene.dropR
        readonly property vector4d dropMore: pour.scene.dropMore
        readonly property vector4d shade: Qt.vector4d(BarLayout.shadowAlpha > 0 || BarLayout.shadowContact > 0 ? BarLayout.shadowReach : 0,
                                                      BarLayout.shadowAlpha, BarLayout.shadowLift, BarLayout.shadowContact)
        readonly property color plateTone: pour.meter ? pour.meter.ground : Colors.surface
        readonly property color bodyTone: Colors.surface
        readonly property color levelTone: pour.meter ? pour.meter.levelTone : Colors.primary
        readonly property color cardTone: pour.card ? pour.card.color : Colors.primaryContainer
        readonly property color edgeTone: Colors.outline
        readonly property color shadeTone: Qt.alpha(BarLayout.shadowTone, 1)
        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/pour.frag.qsb"))
    }
}
