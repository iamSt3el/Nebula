import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: surf

    property bool open: false
    property string zone: ""
    property string mode: ""
    property bool hidden: false
    property rect origin: Qt.rect(0, 0, 0, 0)
    property real goalX: 0
    property real goalY: 0
    property string notchSide: ""
    property real notchAt: 0
    default property alias panes: holder.data

    readonly property Item pane: {
        const kids = holder.children
        for (let i = 0; i < kids.length; i++)
            if (kids[i].mode === surf.mode)
                return kids[i]
        return null
    }
    readonly property real paneW: surf.pane ? Math.max(48, surf.pane.implicitWidth) : 120
    readonly property real paneH: surf.pane ? Math.max(4, surf.pane.implicitHeight) : 56
    readonly property real paneR: surf.pane ? surf.pane.radius : 28
    readonly property rect rect: Qt.rect(card.x, card.y, card.width, card.height)
    readonly property bool settled: !driver.running && surf.open
    readonly property bool shown: card.opacity > 0.01

    property real cx: 0
    property real cy: 0
    property real cw: 60
    property real ch: 4
    property real cr: 2
    property real vx: 0
    property real vy: 0
    property real vw: 0
    property real vh: 0
    property real vr: 0

    function originGoal() {
        const o = surf.origin
        const w = o.width > 0 ? o.width : 60
        const h = Math.max(4, o.height)
        return { x: o.width > 0 ? o.x : surf.width / 2 - 30, y: o.y, w: w, h: h, r: Math.min(w, h) / 2 }
    }

    readonly property var goal: surf.open
        ? { x: Math.round(surf.goalX), y: Math.round(surf.goalY), w: Math.round(surf.paneW), h: Math.round(surf.paneH), r: surf.paneR }
        : surf.originGoal()

    function near() {
        const g = surf.goal
        return Math.abs(g.x - surf.cx) < 0.5 && Math.abs(g.y - surf.cy) < 0.5 && Math.abs(g.w - surf.cw) < 0.5
            && Math.abs(g.h - surf.ch) < 0.5 && Math.abs(g.r - surf.cr) < 0.5
            && Math.abs(surf.vx) + Math.abs(surf.vy) + Math.abs(surf.vw) + Math.abs(surf.vh) < 4
    }

    function snapTo(g) {
        driver.stop()
        surf.cx = g.x
        surf.cy = g.y
        surf.cw = g.w
        surf.ch = g.h
        surf.cr = g.r
        surf.vx = 0
        surf.vy = 0
        surf.vw = 0
        surf.vh = 0
        surf.vr = 0
        surf.moved()
    }

    function kick() {
        if (surf.handing || (surf.open && !surf.entered))
            return
        if (M3Motion.speed <= 0) {
            surf.snapTo(surf.goal)
            return
        }
        if (!driver.running && !surf.near())
            driver.start()
    }

    function step(dt) {
        const g = surf.goal
        const s = Math.max(0.05, M3Motion.speed)
        const kMove = (surf.open ? 380 : 520) / (s * s)
        const kSize = (surf.open ? 420 : 520) / (s * s)
        const cMove = 2 * (surf.open ? 0.82 : 1) * Math.sqrt(kMove)
        const cSize = 2 * (surf.open ? 0.9 : 1) * Math.sqrt(kSize)
        const t = Math.min(0.05, Math.max(0, dt))
        const n = Math.max(1, Math.ceil(t / 0.002))
        const h = t / n
        let x = surf.cx, y = surf.cy, w = surf.cw, hh = surf.ch, r = surf.cr
        let vx = surf.vx, vy = surf.vy, vw = surf.vw, vh = surf.vh, vr = surf.vr
        for (let i = 0; i < n; i++) {
            vx += (-kMove * (x - g.x) - cMove * vx) * h
            vy += (-kMove * (y - g.y) - cMove * vy) * h
            vw += (-kSize * (w - g.w) - cSize * vw) * h
            vh += (-kSize * (hh - g.h) - cSize * vh) * h
            vr += (-kSize * (r - g.r) - cSize * vr) * h
            x += vx * h
            y += vy * h
            w += vw * h
            hh += vh * h
            r += vr * h
        }
        surf.cx = x
        surf.cy = y
        surf.cw = Math.max(1, w)
        surf.ch = Math.max(1, hh)
        surf.cr = Math.max(0, r)
        surf.vx = vx
        surf.vy = vy
        surf.vw = vw
        surf.vh = vh
        surf.vr = vr
        if (surf.near())
            surf.snapTo(g)
        else
            surf.moved()
    }

    FrameAnimation {
        id: driver
        onTriggered: surf.step(frameTime)
    }

    property real hopDistance: 240
    property var lastGoal: null
    property string lastMode: ""
    property real hopA: 1

    function decide() {
        if (surf.handing || (surf.open && !surf.entered))
            return
        const g = surf.goal
        const l = surf.lastGoal
        const sameMode = surf.mode === surf.lastMode
        surf.lastGoal = g
        surf.lastMode = surf.mode
        if (surf.open && surf.shown && l && sameMode && M3Motion.speed > 0
                && Math.abs(g.y - l.y) + Math.abs(g.x - l.x) * 0.25 > surf.hopDistance) {
            hop.restart()
            return
        }
        if (!hop.running)
            surf.kick()
    }

    function land() {
        const g = surf.goal
        const l = surf.cy
        surf.snapTo({ x: g.x, y: g.y + (g.y > l ? -14 : 14), w: g.w, h: g.h, r: g.r })
        surf.kick()
    }

    SequentialAnimation {
        id: hop
        ScriptAction { script: driver.stop() }
        NumberAnimation {
            target: surf
            property: "hopA"
            to: 0
            duration: M3Motion.scaled(110)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.3, 0, 0.8, 0.15, 1, 1]
        }
        ScriptAction { script: surf.land() }
        NumberAnimation {
            target: surf
            property: "hopA"
            to: 1
            duration: M3Motion.scaled(200)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
        }
    }

    onGoalChanged: Qt.callLater(surf.decide)

    property bool entered: false
    property bool handing: false
    property bool followed: false

    function enter() {
        if (!surf.open || surf.entered)
            return
        const h = EditSession.hand
        const taken = h !== null && surf.zone !== "" && h.zone !== surf.zone && Date.now() - h.at < 600
        if (taken) {
            surf.snapTo(h)
            surf.vx = h.vx
            surf.vy = h.vy
            surf.vw = h.vw
            surf.vh = h.vh
            surf.vr = h.vr
            EditSession.hand = null
            fadeA.stop()
            surf.openA = 1
            EditSession.handPeer = surf
        } else {
            if (!surf.shown)
                surf.snapTo(surf.originGoal())
            surf.fade(1)
        }
        surf.entered = true
        surf.lastGoal = surf.goal
        surf.lastMode = surf.mode
        surf.kick()
    }

    function leave() {
        surf.entered = false
        surf.lastGoal = surf.goal
        surf.lastMode = surf.mode
        if (surf.zone !== "" && GlobalStates.editMode && card.opacity > 0.5) {
            EditSession.handPeer = null
            EditSession.hand = {
                zone: surf.zone, at: Date.now(),
                x: surf.cx, y: surf.cy, w: surf.cw, h: surf.ch, r: surf.cr,
                vx: surf.vx, vy: surf.vy, vw: surf.vw, vh: surf.vh, vr: surf.vr
            }
            driver.stop()
            surf.handing = true
            handWait.restart()
            return
        }
        surf.fade(0)
        surf.kick()
    }

    function fade(to) {
        fadeA.stop()
        fadeA.to = to
        fadeA.duration = surf.followed ? M3Motion.scaled(140) : to > 0 ? M3Motion.scaled(120) : M3Motion.scaled(220)
        fadeA.easing.bezierCurve = to > 0 ? [0.2, 0, 0, 1, 1, 1] : [0.3, 0, 0.8, 0.15, 1, 1]
        fadeA.start()
    }

    onOpenChanged: {
        hop.stop()
        surf.hopA = 1
        handWait.stop()
        surf.handing = false
        surf.followed = false
        if (surf.open)
            Qt.callLater(surf.enter)
        else
            surf.leave()
    }

    Connections {
        target: EditSession
        enabled: surf.handing
        function onHandPeerChanged() {
            if (EditSession.handPeer === null || EditSession.handPeer === surf)
                return
            handWait.stop()
            surf.followed = true
            surf.fade(0)
        }
    }

    Timer {
        id: handWait
        interval: 500
        onTriggered: surf.fade(0)
    }

    signal moved

    function follow() {
        const p = EditSession.handPeer
        if (p === null)
            return
        surf.cx = p.cx
        surf.cy = p.cy
        surf.cw = p.cw
        surf.ch = p.ch
        surf.cr = p.cr
    }

    Connections {
        target: surf.followed && surf.openA > 0 ? EditSession.handPeer : null
        ignoreUnknownSignals: true
        function onMoved() { surf.follow() }
    }

    Component.onCompleted: {
        surf.snapTo(surf.originGoal())
        if (surf.open)
            Qt.callLater(surf.enter)
    }

    property real openA: 0
    NumberAnimation {
        id: fadeA
        target: surf
        property: "openA"
        easing.type: Easing.BezierSpline
    }
    property real hideA: surf.hidden ? 0 : 1
    Behavior on hideA { EffectsAnim { speed: "fast" } }
    property real notchA: surf.settled ? 1 : 0
    Behavior on notchA { EffectsAnim { speed: "fast" } }

    RectangularShadow {
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        radius: card.radius
        blur: 22
        offset.y: 6
        color: Qt.alpha("#000000", 0.32)
        opacity: card.opacity
        visible: card.visible
    }

    Rectangle {
        id: notch
        readonly property bool horizontal: surf.notchSide === "top" || surf.notchSide === "bottom"
        visible: surf.notchSide !== "" && card.visible && notch.opacity > 0.01
        opacity: card.opacity * surf.notchA
        z: -1
        width: 14
        height: 14
        radius: 3
        rotation: 45
        color: card.color
        border.width: card.border.width
        border.color: card.border.color
        x: notch.horizontal ? Math.max(card.x + 22, Math.min(card.x + card.width - 36, surf.notchAt - 7))
            : surf.notchSide === "left" ? card.x - 6 : card.x + card.width - 8
        y: notch.horizontal ? (surf.notchSide === "top" ? card.y - 6 : card.y + card.height - 8)
            : Math.max(card.y + 14, Math.min(card.y + card.height - 28, surf.notchAt - 7))
    }

    Rectangle {
        id: card
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        x: surf.cx
        y: surf.cy
        width: surf.cw
        height: surf.ch
        radius: Math.min(surf.cr, Math.min(card.width, card.height) / 2)
        color: Colors.surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colors.outline, 0.18)
        clip: true
        opacity: surf.openA * surf.hideA * surf.hopA
        visible: card.opacity > 0.01

        MouseArea {
            anchors.fill: parent
            enabled: surf.open
        }

        Item {
            id: holder
            readonly property Item surfaceItem: surf
            width: card.width
            height: card.height
        }
    }
}
