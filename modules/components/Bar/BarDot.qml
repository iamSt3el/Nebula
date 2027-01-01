import QtQuick
import qs.modules.settings

QtObject {
    id: root

    property real lead: 45
    property real tail: 50
    property real enterPace: 1
    property real enterDamping: 0
    property real exitPace: 1
    property real exitDamping: 0
    property bool editing: false
    property real reveal: 0

    property bool on: false
    property bool swept: false
    property real room: 0
    property real shape: 0
    property real roomV: 0
    property real shapeV: 0
    property real roomWait: 0
    property real shapeWait: 0
    readonly property bool moving: root.driver.running

    property var edgeL: null
    property var edgeR: null

    signal emptied()

    onEditingChanged: root.sweep()
    onRevealChanged: root.sweep()

    function sweep() {
        if (root.editing && root.reveal > 0.04)
            root.swept = true
        else if (!root.editing && root.reveal <= 0.5)
            root.swept = false
    }

    function smooth(t) {
        const x = Math.max(0, Math.min(1, t))
        return x * x * (3 - 2 * x)
    }

    function fade(u, narrow) {
        return u === 1 ? 1 : root.smooth(narrow ? (u - 0.4) / 0.5 : (u - 0.8) / 0.2)
    }

    function noteEdge(fromRight, e) {
        const was = fromRight ? root.edgeR : root.edgeL
        if (e === was || (e && was && e.gap === was.gap && e.off === was.off && e.r === was.r))
            return
        if (fromRight)
            root.edgeR = e
        else
            root.edgeL = e
    }

    function snap(next) {
        root.on = next
        root.roomV = 0
        root.shapeV = 0
        root.roomWait = 0
        root.shapeWait = 0
        root.room = next ? 1 : 0
        root.shape = next ? 1 : 0
        root.driver.stop()
        if (!next)
            root.emptied()
    }

    function go(next, live) {
        if (root.on === next)
            return
        if (!live || M3Motion.speed <= 0) {
            root.snap(next)
            return
        }
        root.on = next
        root.roomWait = !next && root.room > 0.98 ? root.tail * M3Motion.speed / 1000 : 0
        root.shapeWait = next && root.shape < 0.02 ? root.lead * M3Motion.speed / 1000 : 0
        root.driver.start()
    }

    function advance(x, v, stiffness, damping, t) {
        const goal = root.on ? 1 : 0
        const c = 2 * damping * Math.sqrt(stiffness)
        const n = Math.max(1, Math.ceil(t / 0.002))
        const h = t / n
        for (let i = 0; i < n; i++) {
            v += (-stiffness * (x - goal) - c * v) * h
            x += v * h
        }
        return { x: x, v: v }
    }

    function step(dt) {
        const t = Math.min(0.05, Math.max(0, dt))
        const spec = M3Motion.springSpec("default")
        const pace = root.on ? root.enterPace : root.exitPace
        const own = root.on ? root.enterDamping : root.exitDamping
        const damping = own > 0 && M3Motion.expressive ? own : spec.damping
        let q = { x: root.room, v: root.roomV }
        let u = { x: root.shape, v: root.shapeV }
        if (root.roomWait > 0)
            root.roomWait -= t
        else
            q = root.advance(q.x, q.v, spec.stiffness, spec.damping, t)
        if (root.shapeWait > 0)
            root.shapeWait -= t
        else
            u = root.advance(u.x, u.v, spec.stiffness * pace, damping, t)
        const still = p => Math.abs(p.x - (root.on ? 1 : 0)) < 0.0005 && Math.abs(p.v) < 0.005
        const idle = root.roomWait <= 0 && root.shapeWait <= 0
        if (idle && (root.on ? still(q) && still(u) : q.x <= 0 || still(q))) {
            root.snap(root.on)
            return
        }
        if (!root.on && u.x <= 0)
            u = { x: 0, v: 0 }
        root.roomV = q.v
        root.shapeV = u.v
        root.shape = u.x
        root.room = q.x
    }

    property FrameAnimation driver: FrameAnimation {
        onTriggered: root.step(frameTime)
    }
}
