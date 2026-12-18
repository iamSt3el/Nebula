import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.NotifKit
import qs.modules.components.Bar
import "../../utils/Bezier.js" as Bezier

Item {
    id: root

    required property Item host

    readonly property var lead: root.host.shown
    property var openN: null
    readonly property int fitRows: Math.max(1, Math.floor((root.limBottom - root.limTop - 24 - root.boxH - 52 - root.openExtra) / (root.rowH + 3)))
    readonly property var queue: root.host.live.filter(n => n !== root.lead).slice(0, root.fitRows)
    readonly property int hiddenN: Math.max(0, root.host.live.length - 1 - root.queue.length)
    readonly property var onScreenList: root.host.live.filter(n => n === root.lead || root.queue.indexOf(n) >= 0)
    property string visKey: ""
    onOnScreenListChanged: if (root.visKey !== "") ServiceNotification.setVisible(root.visKey, root.onScreenList)
    Component.onDestruction: {
        ServiceNotification.setVisible(root.visKey, null)
        if (BarLayout.notifIsland === root)
            BarLayout.notifIsland = null
    }
    readonly property int waiting: Math.max(0, root.host.live.length - 1)
    readonly property bool critical: root.lead?.isCritical ?? false
    readonly property color fill: root.critical ? Colors.errorContainer : Colors.surfaceContainerLowest

    property point p: Qt.point(root.width / 2, 48)
    property string dir: "top"
    readonly property bool across: root.dir === "left" || root.dir === "right"
    property real openExtra: 0
    readonly property real deckNeed: 52 + root.queue.length * (root.rowH + 3)
        + (root.openN !== null && root.queue.indexOf(root.openN) >= 0 ? root.openExtra : 0)
    readonly property real idealY: root.across ? root.p.y - root.boxH / 2
                                               : (root.dir === "top" ? root.p.y + root.gap : root.p.y - root.gap - root.boxH)
    readonly property real spaceBelow: root.limBottom - (root.idealY + root.boxH) - 12
    readonly property real spaceAbove: root.idealY - root.limTop - 12
    readonly property real deckExtent: root.queue.length > 0
        ? Math.max(0, deckCol.height + root.lerp(7 - root.capH, 3, root.fan)) + 44 * root.fan : 0
    readonly property bool listDown: root.dir !== "bottom"
        ? root.spaceBelow >= root.deckNeed || root.spaceBelow >= root.spaceAbove
        : !(root.spaceAbove >= root.deckNeed || root.spaceAbove >= root.spaceBelow)
    readonly property real gap: 10

    readonly property real capW: Math.min(340, root.width - 24)
    readonly property real capH: 44
    readonly property real rowH: 64
    readonly property real cardW: Math.min(400, root.width - 24)

    property bool expanded: false
    property bool fanned: false
    property bool pinned: false
    property var keyFace: null
    property var typeFace: null
    readonly property bool typing: root.typeFace?.typing ?? false
    readonly property bool hovering: boxHover.hovered || deckHover.hovered || clearHover.hovered
    readonly property bool holding: root.hovering || root.pinned || root.typing
    onHoldingChanged: root.host.hovered = root.holding

    Binding {
        target: GlobalStates
        property: "notifReplyOpen"
        value: root.t > 0.5 && (root.keyFace?.wantsKeys ?? false)
    }

    function claimKeys(f, on) {
        if (on)
            root.keyFace = f
        else if (root.keyFace === f)
            root.keyFace = null
    }

    function claimTyping(f, on) {
        if (on)
            root.typeFace = f
        else if (root.typeFace === f)
            root.typeFace = null
    }

    property real m: (root.waiting > 0 ? root.openN === root.lead : root.expanded) ? 1 : 0
    Behavior on m {
        NumberAnimation {
            duration: M3Motion.spatialDuration("default")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
        }
    }
    property real fan: root.fanned && root.queue.length > 0 ? 1 : 0
    Behavior on fan {
        NumberAnimation {
            duration: M3Motion.spatialDuration("default")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.fanned ? [0.2, 0.0, 0.0, 1.0, 1, 1] : [0.3, 0.0, 0.1, 1.0, 1, 1]
        }
    }
    readonly property real boxW: leadFace.width
    readonly property real boxH: leadFace.height

    function rowFan(step) {
        const n = Math.max(1, root.queue.length)
        const st = n > 1 ? Math.min(0.1, 0.5 / (n - 1)) : 0
        return Math.max(0, Math.min(1, (root.fan - st * step) / (1 - st * (n - 1))))
    }

    function mix(a, b, k) {
        return Qt.tint(a, Qt.alpha(b, Math.max(0, Math.min(1, k))))
    }

    property bool handedOff: false
    property bool snapT: false
    property real t: root.host.active && !root.handedOff ? 1 : 0
    Behavior on t {
        enabled: !root.snapT
        NumberAnimation {
            duration: M3Motion.scaled(root.host.active ? 500 : 420)
            easing.type: Easing.Linear
        }
    }
    readonly property real pt: Bezier.at(0.2, 0, 0, 1, root.t)
    readonly property real showT: Bezier.at(0, 0, 0.6, 1, Math.max(0, Math.min(1, (root.t * 500 - 60) / 200)))
    readonly property real heroK: Math.max(0, Math.min(1, (root.pt - 0.1) / 0.5))
    property rect src: Qt.rect(root.p.x - 20, root.p.y - 20, 40, 40)
    readonly property real srcR: Math.min(root.src.width, root.src.height) / 2
    readonly property bool roomRight: root.p.x + root.gap + root.boxW <= root.width - 12
    readonly property bool roomLeft: root.p.x - root.gap - root.boxW >= 12
    readonly property bool toRight: root.dir === "left" ? root.roomRight || !root.roomLeft : !root.roomLeft && root.roomRight
    readonly property real restX0: root.across ? (root.toRight ? root.p.x + root.gap : root.p.x - root.gap - root.boxW)
                                               : root.clampX(root.p.x - root.boxW / 2, root.boxW)
    readonly property real restX: root.restX0 + root.shove.x
    readonly property real restY: root.restY0 + root.shove.y

    property rect osdR: Qt.rect(0, 0, 0, 0)
    readonly property bool osdUp: BarLayout.osdBlock !== null
    onOsdUpChanged: if (!root.osdUp) root.osdR = Qt.rect(0, 0, 0, 0)

    FrameAnimation {
        running: root.osdUp && root.host.active
        onTriggered: {
            const b = BarLayout.osdBlock
            if (!b)
                return
            const r = b.panelSceneRect()
            const m = root.mapFromItem(null, r.x, r.y, r.width, r.height)
            if (m.x !== root.osdR.x || m.y !== root.osdR.y || m.width !== root.osdR.width || m.height !== root.osdR.height)
                root.osdR = m
        }
    }

    readonly property point shove: {
        const R = root.osdR
        if (R.width < 1 || R.height < 1)
            return Qt.point(0, 0)
        const g = 8
        const l = root.restX0, r = root.restX0 + root.boxW
        const deckUp = root.across ? !root.listDown : root.dir === "bottom"
        const t = root.restY0 - (deckUp ? root.deckExtent : 0)
        const b = root.restY0 + root.boxH + (deckUp ? 0 : root.deckExtent)
        const xs = R.x < r && R.x + R.width > l
        const ys = R.y < b && R.y + R.height > t
        switch (root.dir) {
        case "top":
            return xs && R.y < b ? Qt.point(0, Math.max(0, R.y + R.height + g - t)) : Qt.point(0, 0)
        case "bottom":
            return xs && R.y + R.height > t ? Qt.point(0, Math.min(0, R.y - g - b)) : Qt.point(0, 0)
        case "left":
            return ys && R.x < r ? Qt.point(Math.max(0, R.x + R.width + g - l), 0) : Qt.point(0, 0)
        default:
            return ys && R.x + R.width > l ? Qt.point(Math.min(0, R.x - g - r), 0) : Qt.point(0, 0)
        }
    }

    readonly property real restY0: {
        if (!root.across)
            return root.idealY
        const total = root.boxH + root.deckExtent
        if (root.listDown)
            return root.clampY(root.idealY, total)
        return root.clampY(root.idealY - root.deckExtent, total) + root.deckExtent
    }
    readonly property bool shadeReady: BarLayout.isPlaced(BarLayout.panelHostItem("notifications"))

    function lerp(a, b, k) {
        return a + (b - a) * k
    }

    function ago(n) {
        const mins = (Date.now() - (n?.arrivalTimestamp ?? Date.now())) / 60000
        return mins < 1 ? "now" : mins < 60 ? Math.floor(mins) + " min" : Math.floor(mins / 60) + " h"
    }

    function toShade(n, item) {
        if (!n || !item || root.handedOff)
            return
        if (root.absorbToShade())
            return
        const r = item.mapToItem(null, 0, 0, item.width, item.height)
        const key = "notif:" + (n.appName ?? "")
        const go = list => {
            root.snapT = true
            root.handedOff = true
            root.snapT = false
            handoffReset.restart()
            BarLayout.handOff("notifications", r, list, null, true)
        }
        if (!item.grabToImage(res => go([{ key: key, url: res.url, grab: res, rect: r }])))
            go([])
    }

    property bool absorbing: false

    function absorbToShade() {
        if (!root.host.active || root.handedOff || root.absorbing || root.t < 0.9 || !root.lead)
            return false
        const parts = [{ n: root.lead, item: box }]
        for (let i = 0; i < deckRep.count; i++) {
            const q = deckRep.itemAt(i)
            if (q && q.visible && q.opacity > 0.05 && q.card.height > 2)
                parts.push({ n: q.modelData, item: q.card })
        }
        let u = null
        for (const p of parts) {
            const r = p.item.mapToItem(null, 0, 0, p.item.width, p.item.height)
            p.rect = r
            if (!u) {
                u = r
            } else {
                const x = Math.min(u.x, r.x), y = Math.min(u.y, r.y)
                u = Qt.rect(x, y, Math.max(u.x + u.width, r.x + r.width) - x, Math.max(u.y + u.height, r.y + r.height) - y)
            }
        }
        root.absorbing = true
        const list = []
        let pending = parts.length
        let done = false
        const finish = () => {
            if (done)
                return
            done = true
            absorbGuard.stop()
            root.absorbing = false
            root.snapT = true
            root.handedOff = true
            root.snapT = false
            handoffReset.restart()
            BarLayout.handOff("notifications", u, list.slice(), null, true)
        }
        absorbGuard.finish = finish
        absorbGuard.restart()
        for (const p of parts) {
            const key = "notif:" + (p.n?.appName ?? "")
            const r = p.rect
            const ok = p.item.grabToImage(res => {
                list.push({ key: key, url: res.url, grab: res, rect: r })
                if (--pending === 0)
                    finish()
            })
            if (!ok && --pending === 0)
                finish()
        }
        return true
    }

    Timer {
        id: absorbGuard
        property var finish: null
        interval: 120
        onTriggered: if (absorbGuard.finish) absorbGuard.finish()
    }

    onHoveringChanged: {
        if (root.hovering)
            leaveTimer.stop()
        else
            leaveTimer.restart()
    }

    onTypingChanged: if (!root.typing && !root.hovering) leaveTimer.restart()

    Timer {
        id: leaveTimer
        interval: 350
        onTriggered: {
            if (root.pinned || root.typing)
                return
            root.expanded = false
            root.fanned = false
            root.openN = null
        }
    }

    Timer {
        id: handoffReset
        interval: 1500
        onTriggered: root.handedOff = false
    }

    Timer {
        id: pinTimer
        interval: 3000
        onTriggered: {
            root.pinned = false
            if (!root.hovering)
                leaveTimer.restart()
        }
    }

    function openQueued(n) {
        root.openN = root.openN === n ? null : n
        root.openExtra = 0
        root.pinned = true
        leaveTimer.stop()
        pinTimer.restart()
    }

    function clickRow(n, button) {
        if (button === Qt.MiddleButton)
            root.closeNotif(n)
        else
            root.openQueued(n)
    }

    property bool sweeping: false
    property real clearK: root.sweeping ? 0 : 1
    Behavior on clearK { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    function dismissAll() {
        root.sweeping = true
        const rest = root.host.live.filter(n => n !== root.lead).reverse()
        rest.forEach((n, i) => root.leave(n, true, 35 * i))
        root.leave(root.lead, true, 35 * rest.length + 200)
    }

    property var dragN: null
    property var dragTarget: null
    property real dragD: 0
    readonly property real swipeLimit: Math.max(60, root.cardW * 0.3)
    signal leaveRequested(var n, bool toRight, int delay)

    function leave(n, toRight, delay) {
        if (n)
            root.leaveRequested(n, toRight, delay)
    }

    function closeNotif(n) {
        if (!n)
            return
        if (n === root.lead)
            root.dismiss(n)
        else
            root.leaveRequested(n, true, -1)
    }

    function follow(step) {
        if (root.dragTarget === null || root.dragD === 0)
            return 0
        const at = root.dragTarget === root.lead ? -1 : root.queue.indexOf(root.dragTarget)
        const diff = Math.abs(step - at)
        if (diff === 0)
            return root.dragD
        if (Math.abs(root.dragD) > root.swipeLimit)
            return 0
        return diff === 1 ? root.dragD * 0.3 : diff === 2 ? root.dragD * 0.1 : 0
    }

    property bool leadLeaving: false
    property var leadLeavingN: null
    property real leadFling: 0
    readonly property real leadFollow: root.leadLeaving ? 0 : root.follow(-1)
    property real leadSx: root.leadFollow
    Behavior on leadSx {
        enabled: root.dragN === null && !root.leadLeaving
        SpringAnimation {
            spring: Appearance.motion.swipeSpring
            damping: Appearance.motion.swipeDamping
            mass: Appearance.motion.swipeMass
            epsilon: 0.4
        }
    }
    readonly property real leadOff: root.leadSx + root.leadFling
    readonly property real baseX: root.lerp(root.src.x, root.restX, root.pt)

    Connections {
        target: root
        function onLeaveRequested(n, toRight, delay) {
            if (n !== root.lead || root.leadLeaving || leadWait.running)
                return
            root.leadLeavingN = n
            root.leadToRight = toRight
            if (delay <= 0) {
                root.leadGo()
                return
            }
            leadWait.interval = delay
            leadWait.start()
        }
    }

    property bool leadToRight: true

    Timer {
        id: leadWait
        onTriggered: root.leadGo()
    }

    function leadGo() {
        const n = root.leadLeavingN
        if (!n || n !== root.lead) {
            root.leadLeavingN = null
            return
        }
        leadFlingTo.from = root.leadSx
        leadFlingTo.to = root.leadToRight ? box.width + 48 : -(box.width + 48)
        root.leadLeaving = true
        leadLeaveSeq.start()
    }

    SequentialAnimation {
        id: leadLeaveSeq
        NumberAnimation { id: leadFlingTo; target: root; property: "leadFling"; duration: 220; easing.type: Easing.InCubic }
        ScriptAction { script: root.finishLeadLeave() }
    }

    function finishLeadLeave() {
        const n = root.leadLeavingN
        const last = root.host.live.length <= 1
        const promote = !last && root.fan > 0.5 && root.queue.length > 0
        const step = (root.rowH + 3) * (root.listDown ? 1 : -1)
        root.promoting = promote
        if (last) {
            root.snapT = true
            root.handedOff = true
            root.flingHide = true
        }
        root.dismiss(n)
        if (last && !root.host.active)
            root.endFlingHide()
        root.promoting = false
        if (promote) {
            root.swap = 1
            root.shiftY = step
            shiftAnim.restart()
        }
        root.leadLeavingN = null
        root.leadFling = 0
        root.leadLeaving = false
        if (root.host.live.length === 0)
            root.sweeping = false
    }

    component SwipeArea: MouseArea {
        id: sa
        property var notif: null
        property bool swipeable: true
        property real pressX: 0
        property bool dragging: false
        signal tapped(int button)
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        preventStealing: true

        onPressed: event => {
            sa.pressX = sa.mapToItem(root, event.x, event.y).x
            sa.dragging = false
        }
        onPositionChanged: event => {
            if (!sa.pressed || !sa.swipeable || !(sa.pressedButtons & Qt.LeftButton))
                return
            const d = sa.mapToItem(root, event.x, event.y).x - sa.pressX
            if (!sa.dragging) {
                if (Math.abs(d) < 6)
                    return
                sa.dragging = true
                root.dragTarget = sa.notif
                root.dragN = sa.notif
            }
            root.dragD = d
        }
        onReleased: event => {
            if (!sa.dragging) {
                sa.tapped(event.button)
                return
            }
            sa.dragging = false
            const d = root.dragD
            const n = sa.notif
            if (Math.abs(d) > root.swipeLimit)
                root.leave(n, d > 0, 0)
            root.dragN = null
            root.dragD = 0
        }
        onCanceled: {
            if (!sa.dragging)
                return
            sa.dragging = false
            root.dragN = null
            root.dragD = 0
        }
    }

    Connections {
        target: root.host
        function onActiveChanged() {
            if (!root.host.active) {
                if (root.flingHide)
                    root.endFlingHide()
                root.expanded = false
                root.fanned = false
                root.openN = null
            } else {
                root.place()
            }
        }
    }

    property bool flingHide: false

    function endFlingHide() {
        root.flingHide = false
        root.handedOff = false
        root.snapT = false
    }

    property bool promoting: false
    property real shiftY: 0
    NumberAnimation { id: shiftAnim; target: root; property: "shiftY"; to: 0; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }

    onLeadChanged: if (root.t > 0.5 && !root.promoting) swapAnim.restart()

    onWaitingChanged: {
        if (root.waiting === 0) {
            root.fanned = false
            root.expanded = root.openN !== null && root.openN === root.lead
            root.openN = null
        } else if (root.hovering) {
            root.fanned = true
        }
    }

    property real swap: 1
    NumberAnimation { id: swapAnim; target: root; property: "swap"; from: 0; to: 1; duration: M3Motion.effectsDuration("default") }

    property real limTop: 0
    property real limBottom: root.height

    function place() {
        let lt = ServiceGaps.borderFor("top"), lb = root.height - ServiceGaps.borderFor("bottom")
        for (const s of root.host.surfaces) {
            if (!s || !s.visible || !s.present)
                continue
            if (s.side === "top")
                lt = Math.max(lt, s.bandRect.y + s.bandRect.height)
            else if (s.side === "bottom")
                lb = Math.min(lb, s.bandRect.y)
        }
        root.limTop = lt
        root.limBottom = lb
        const id = root.host.islandAnchor
        if (id !== "") {
            for (const s of root.host.surfaces) {
                if (!s || !s.visible || !s.present)
                    continue
                const pool = s.ghost ? (s.blockItems ?? []).filter(b => b && b.parent) : s.visibleBlocks
                for (const b of pool) {
                    if (!b.hasItem(id))
                        continue
                    const rc = s.blockRect(b)
                    const along = s.ghost ? 0 : b.centerOfItem(id)
                    const it = b.itemFor(id)
                    const inset = ServiceGaps.borderFor(s.side)
                    switch (s.side) {
                    case "top":    root.p = Qt.point(rc.x + along, s.ghost ? inset : rc.y + rc.height); break
                    case "bottom": root.p = Qt.point(rc.x + along, s.ghost ? root.height - inset : rc.y); break
                    case "left":   root.p = Qt.point(s.ghost ? inset : rc.x + rc.width, rc.y + along); break
                    default:       root.p = Qt.point(s.ghost ? root.width - inset : rc.x, rc.y + along)
                    }
                    if (it && it.width > 0 && !s.ghost)
                        root.src = it.mapToItem(root, 0, 0, it.width, it.height)
                    else
                        root.src = Qt.rect(root.p.x - 20, root.p.y - 20, 40, 40)
                    root.dir = s.side
                    return
                }
            }
        }
        const top = root.host.surfaces.find(s => s && s.visible && s.present && s.side === "top")
        root.p = Qt.point(root.width / 2, top ? top.bandRect.y + top.bandRect.height : Math.max(8, ServiceGaps.borderFor("top")))
        root.src = Qt.rect(root.p.x - 20, root.p.y - 20, 40, 40)
        root.dir = "top"
    }

    Component.onCompleted: {
        if (!BarLayout.notifIsland)
            BarLayout.notifIsland = root
        root.place()
        root.visKey = ServiceNotification.newVisibleKey()
        ServiceNotification.setVisible(root.visKey, root.onScreenList)
    }

    Timer {
        interval: 250
        repeat: true
        running: root.t > 0.001
        onTriggered: root.place()
    }

    function clampX(x, w) {
        return Math.max(12, Math.min(root.width - w - 12, x))
    }

    function clampY(y, h) {
        return Math.max(root.limTop + 12, Math.min(root.limBottom - h - 12, y))
    }

    function dismiss(n) {
        if (n)
            n.popup = false
    }

    function defaultOf(n) {
        return (n?.notification?.actions ?? []).find(a => a.identifier === "default") ?? null
    }

    function openDefault(n) {
        const d = root.defaultOf(n)
        if (!d)
            return false
        if (Features.genie) ServiceGenie.armNotif(root, n)
        d.invoke()
        root.dismiss(n)
        return true
    }

    readonly property rect hit: {
        if (root.t < 0.01)
            return Qt.rect(0, 0, 0, 0)
        let x0 = box.x, y0 = box.y, x1 = box.x + box.width, y1 = box.y + box.height
        for (const it of [deckCol, clearBtn]) {
            if (!it.visible)
                continue
            x0 = Math.min(x0, it.x); y0 = Math.min(y0, it.y)
            x1 = Math.max(x1, it.x + it.width); y1 = Math.max(y1, it.y + it.height)
        }
        return Qt.rect(x0, y0, x1 - x0, y1 - y0)
    }

    component Avatar: Item {
        id: av
        property var notif: null
        property real box: 30
        property color tile: Colors.primaryContainer
        property color tileInk: Colors.primaryContainerText
        property real res: av.box * 2
        property bool noImage: false
        readonly property string img: {
            if (av.noImage)
                return ""
            const s = IconUtil.imageSource(av.notif?.image)
            return s !== "" && !s.startsWith("image://icon/") ? s : ""
        }
        readonly property string symbol: IconUtil.notifSymbol(av.notif?.appIcon, av.notif?.appName)
        implicitWidth: av.box
        implicitHeight: av.box

        ClippingRectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            visible: av.img !== ""
            radius: av.box / 2
            color: Colors.surfaceContainerHighest
            Image {
                anchors.fill: parent
                source: av.img
                sourceSize: Qt.size(av.res, av.res)
                asynchronous: av.img.startsWith("file:")
                fillMode: Image.PreserveAspectCrop
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: av.img === ""
            radius: av.box / 2
            color: av.tile

            Image {
                id: appIcon
                anchors.centerIn: parent
                width: av.box * 0.62
                height: width
                source: av.symbol === "" && (av.notif?.appIcon || av.notif?.appName) ? IconUtil.getIconPath(av.notif.appIcon || av.notif.appName, "") : ""
                sourceSize: Qt.size(av.res, av.res)
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                visible: appIcon.status !== Image.Ready
                content: av.symbol !== "" ? av.symbol : av.notif?.isCritical ? "priority_high" : "notifications"
                iconSize: av.box * 0.52
                customColor: av.tileInk
            }
        }
    }

    component IslandButton: Rectangle {
        id: rb
        property string icon: ""
        property color ink: Colors.surfaceText
        signal clicked()
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        Layout.alignment: Qt.AlignTop
        radius: 15
        color: rbMa.containsMouse ? Qt.alpha(rb.ink, 0.18) : Qt.alpha(rb.ink, 0.08)
        Behavior on color { EffectsColorAnim { speed: "fast" } }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: rb.icon
            iconSize: 15
            customColor: rb.ink
        }

        MouseArea {
            id: rbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rb.clicked()
        }
    }

    component Face: Item {
        id: face
        property var notif: null
        property real m: 0
        property real rk: 0
        property real fade: 1
        property bool avatarShown: true
        property bool ring: true
        signal shadeClicked()

        readonly property bool critical: face.notif?.isCritical ?? false
        readonly property bool sticky: face.critical && (SettingsConfig.notifications?.urgentSticky ?? true)
        readonly property color ink: face.critical ? Colors.errorContainerText : Colors.surfaceText
        readonly property color subInk: face.critical ? Qt.alpha(Colors.errorContainerText, 0.8) : Colors.surfaceVariantText
        readonly property var acts: {
            const out = []
            if (root.defaultOf(face.notif))
                out.push({ text: "Open", isDefault: true })
            for (const a of (face.notif?.actions ?? []))
                out.push(a)
            return out.slice(0, 3)
        }
        readonly property string summary: face.notif?.summary || face.notif?.appName || ""
        readonly property string bodyText: (face.notif?.body ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim()
        readonly property string kind: heroImg.ok ? "hero" : (face.notif?.notification?.hasInlineReply ?? false) ? "reply" : "plain"
        readonly property bool hero: face.kind === "hero"
        readonly property bool reply: face.kind === "reply"
        readonly property real capFade: 1 - Math.min(1, face.m / 0.3)
        readonly property real cardFade: Math.max(0, Math.min(1, (face.m - 0.3) / 0.366))
        readonly property real big: Math.max(face.rk, face.m)
        readonly property real heroH: Math.round((root.cardW - 16) * heroImg.ratio)
        readonly property real cardH: cardBody.implicitHeight + 32
        readonly property real w0: root.lerp(root.capW, root.cardW, face.rk)
        readonly property real h0: root.lerp(root.capH, root.rowH, face.rk)
        readonly property real capTitleW: Math.min(capTitle.implicitWidth, root.capW * 0.42)
        readonly property real tail: face.hero ? 66 : face.ring ? 42 : 16
        readonly property real avX: root.lerp(root.lerp(7, 14, face.rk), cardBody.x + cardHead.x + cardAvSlot.x, face.m)
        readonly property real avY: root.lerp(root.lerp(7, 12, face.rk), cardBody.y + cardHead.y + cardAvSlot.y, face.m)
        readonly property real avS: root.lerp(root.lerp(30, 40, face.rk), cardAvSlot.width, face.m)
        readonly property real ringX: root.lerp(root.capW - 36, face.w0 - 38, face.rk)
        readonly property real ringY: root.lerp(11, 21, face.rk)
        readonly property bool wantsKeys: face.reply && face.m > 0.5
        readonly property bool typing: replyInput.activeFocus || replyInput.text.length > 0
        onWantsKeysChanged: root.claimKeys(face, face.wantsKeys)
        onTypingChanged: root.claimTyping(face, face.typing)

        function send() {
            const text = replyInput.text.trim()
            const n = face.notif
            if (text === "" || !n?.notification)
                return
            n.notification.sendInlineReply(text)
            replyInput.text = ""
            replyInput.focus = false
            root.dismiss(n)
        }

        width: root.lerp(face.w0, root.cardW, face.m)
        height: root.lerp(face.h0, face.cardH, face.m)

        CustomText {
            id: capTitle
            visible: false
            content: face.summary
            size: 13
            weight: 600
        }

        CustomText {
            visible: opacity > 0.001
            opacity: face.fade * face.capFade
            x: root.lerp(47 + face.capTitleW + 10, 66, face.rk * face.rk)
            y: root.lerp((root.capH - implicitHeight) / 2, 35, Math.sqrt(face.rk))
            width: Math.max(0, root.lerp(root.capW - (57 + face.capTitleW) - face.tail, face.w0 - 82 - (face.hero ? 56 : 0), face.rk))
            content: face.bodyText
            size: 13
            weight: 400
            elide: Text.ElideRight
            maximumLineCount: 1
            customColor: face.subInk
        }

        CustomText {
            visible: !face.hero && opacity > 0.001
            opacity: face.fade * face.capFade * face.rk
            x: face.w0 - 16 - implicitWidth
            y: 14
            content: {
                face.rk
                return root.ago(face.notif)
            }
            size: 12
            weight: 400
            customColor: face.subInk
        }

        Item {
            visible: face.ring && !face.hero && opacity > 0.001
            opacity: face.fade * face.capFade * (1 - face.rk)
            x: face.ringX
            y: face.ringY
            width: 22
            height: 22

            NotifRing {
                anchors.fill: parent
                visible: !face.sticky
                stroke: 2.5
                remaining: (face.notif?.progressValue ?? -1) >= 0 ? face.notif.progressValue / 100
                                                                  : Math.max(0, 1 - (face.notif?.progress ?? 0))
                ink: face.ink
                accent: face.critical ? Colors.errorContainerText : Colors.primary
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                visible: face.sticky
                content: "close"
                iconSize: 15
                customColor: face.ink
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                enabled: face.sticky
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeNotif(face.notif)
            }
        }

        Item {
            anchors.fill: parent
            clip: true
            visible: face.cardFade > 0.001

            ColumnLayout {
                id: cardBody
                x: 16
                y: 16
                width: root.cardW - 32
                opacity: face.cardFade * face.fade
                spacing: 14

                Item {
                    visible: face.hero
                    Layout.fillWidth: true
                    Layout.preferredHeight: face.heroH - 8
                }

                RowLayout {
                    id: cardHead
                    Layout.fillWidth: true
                    spacing: 12

                    Item {
                        id: cardAvSlot
                        Layout.preferredWidth: face.hero ? 40 : 44
                        Layout.preferredHeight: face.hero ? 40 : 44
                    }

                    ColumnLayout {
                        id: cardTitleCol
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        CustomText {
                            id: cardTitle
                            opacity: 0
                            Layout.fillWidth: true
                            content: face.summary
                            size: 15
                            weight: 600
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            customColor: face.ink
                        }

                        CustomText {
                            Layout.fillWidth: true
                            visible: content !== "" && content !== face.summary
                            content: face.notif?.appName ?? ""
                            size: 12
                            weight: 400
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            customColor: face.subInk
                        }
                    }

                    IslandButton {
                        visible: root.shadeReady
                        icon: "open_in_full"
                        ink: face.ink
                        onClicked: face.shadeClicked()
                    }

                    IslandButton {
                        icon: "close"
                        ink: face.ink
                        onClicked: root.closeNotif(face.notif)
                    }
                }

                CustomText {
                    Layout.fillWidth: true
                    visible: !face.reply && !fileCard.ok && face.bodyText !== ""
                    content: face.bodyText
                    size: 15
                    weight: 400
                    customColor: face.ink
                    wrapMode: Text.Wrap
                    maximumLineCount: face.hero ? 2 : 4
                    elide: Text.ElideRight
                    lineHeight: 1.1
                }

                NotifProgress {
                    Layout.fillWidth: true
                    notif: face.notif
                    subInk: face.subInk
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    visible: face.reply && face.bodyText !== ""
                    Layout.preferredWidth: Math.min(cardBody.width - 40, bubbleText.implicitWidth + 28)
                    Layout.preferredHeight: bubbleText.implicitHeight + 22
                    topLeftRadius: 6
                    topRightRadius: 20
                    bottomLeftRadius: 20
                    bottomRightRadius: 20
                    color: face.critical ? Qt.alpha(face.ink, 0.12) : Colors.surfaceContainerHigh

                    CustomText {
                        id: bubbleText
                        x: 14
                        y: 11
                        width: parent.width - 28
                        content: face.bodyText
                        size: 14
                        weight: 400
                        customColor: face.ink
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        elide: Text.ElideRight
                        lineHeight: 1.1
                    }
                }

                NotifFile {
                    id: fileCard
                    Layout.fillWidth: true
                    notif: face.notif
                    ink: face.ink
                    subInk: face.subInk
                    onOpened: root.dismiss(face.notif)
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: face.acts.length > 0 && !(fileCard.ok && fileCard.found !== "")
                    spacing: 8

                    Repeater {
                        model: face.acts

                        delegate: M3Button {
                            id: actBtn
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            variant: actBtn.index === 0 && !face.reply ? "filled" : "tonal"
                            label: actBtn.modelData.text ?? ""
                            onClicked: {
                                const a = actBtn.modelData
                                const n = face.notif
                                if (a.isDefault) {
                                    root.openDefault(n)
                                    return
                                }
                                if (Features.genie) ServiceGenie.armNotif(actBtn, n)
                                a.invoke()
                                root.dismiss(n)
                            }
                        }
                    }
                }

                RowLayout {
                    id: replyRow
                    Layout.fillWidth: true
                    visible: face.reply
                    spacing: 8

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        radius: 24
                        color: Colors.surfaceContainer
                        border.width: replyInput.activeFocus ? 2 : 1
                        border.color: replyInput.activeFocus ? Colors.primary : Colors.outlineVariant
                        Behavior on border.color { EffectsColorAnim { speed: "fast" } }

                        CustomText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            visible: replyInput.text === ""
                            content: face.notif?.notification?.inlineReplyPlaceholder || ("Reply to " + face.summary)
                            size: 14
                            weight: 400
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            customColor: face.subInk
                        }

                        TextInput {
                            id: replyInput
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: face.ink
                            selectionColor: Colors.primary
                            selectedTextColor: Colors.primaryText
                            selectByMouse: true
                            font.family: capTitle.font.family
                            font.pixelSize: 14
                            onAccepted: face.send()
                            Keys.onEscapePressed: replyInput.focus = false
                        }
                    }

                    Item {
                        id: sendSlot
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                    }
                }
            }
        }

        Rectangle {
            visible: face.reply && opacity > 0.001
            opacity: face.cardFade * face.fade
            x: root.lerp(face.ringX, cardBody.x + replyRow.x + sendSlot.x, face.m)
            y: root.lerp(face.ringY, cardBody.y + replyRow.y + sendSlot.y, face.m)
            width: root.lerp(22, 48, face.m)
            height: width
            radius: root.lerp(11, 16, face.m)
            color: replyInput.text.trim() !== "" ? Colors.primary : Colors.secondaryContainer
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "send"
                iconSize: Math.round(root.lerp(11, 20, face.m))
                customColor: replyInput.text.trim() !== "" ? Colors.primaryText : Colors.secondaryContainerText
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: face.send()
            }
        }

        NotifHero {
            id: heroImg
            notif: face.notif
            showDims: face.m > 0.95
            opacity: face.fade
            x: root.lerp(root.lerp(root.capW - 56, face.w0 - 62, face.rk), 8, face.m)
            y: root.lerp(root.lerp(6, 12, face.rk), 8, face.m)
            width: root.lerp(root.lerp(46, 48, face.rk), root.cardW - 16, face.m)
            height: root.lerp(root.lerp(32, 40, face.rk), face.heroH, face.m)
            radius: root.lerp(root.lerp(10, 12, face.rk), 24, face.m)
        }

        Item {
            readonly property real k: Math.max(0, Math.min(1, (face.big - 0.4) / 0.2))
            x: root.lerp(root.lerp(47, 66, face.rk), cardBody.x + cardHead.x + cardTitleCol.x + cardTitle.x, face.m)
            y: root.lerp(root.lerp((root.capH - capTitle.implicitHeight) / 2, 13, face.rk), cardBody.y + cardHead.y + cardTitleCol.y + cardTitle.y, face.m)
            width: Math.max(0, root.lerp(root.lerp(face.capTitleW, face.w0 - 126, face.rk), cardTitle.width, face.m))
            height: root.lerp(capTitle.implicitHeight, cardTitle.height, face.big)
            opacity: face.fade

            CustomText {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                opacity: 1 - parent.k
                content: face.summary
                size: 13
                weight: 600
                elide: Text.ElideRight
                maximumLineCount: 1
                customColor: face.ink
            }

            CustomText {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                opacity: parent.k
                content: face.summary
                size: 15
                weight: 600
                elide: Text.ElideRight
                maximumLineCount: 1
                customColor: face.ink
            }
        }

        Avatar {
            visible: face.avatarShown
            x: face.avX
            y: face.avY
            width: face.avS
            height: face.avS
            opacity: face.fade
            notif: face.notif
            box: face.avS
            res: 88
            noImage: face.hero
            tile: face.critical ? Colors.error : Colors.primaryContainer
            tileInk: face.critical ? Colors.errorText : Colors.primaryContainerText
        }
    }

    Item {
        id: box
        z: 3
        visible: root.t > 0.001
        width: root.lerp(root.src.width, root.boxW, root.pt)
        height: root.lerp(root.src.height, root.boxH, root.pt)
        x: root.baseX + root.leadOff
        y: root.lerp(root.src.y, root.restY, root.pt) + root.shiftY
        clip: root.pt < 0.999
        opacity: 1 - Math.min(1, Math.abs(root.leadOff) / Math.max(1, box.width))

        readonly property real outer: root.lerp(root.srcR, root.lerp(22, 24, root.fan) + 6 * root.m, root.pt)
        readonly property real inner: root.lerp(box.outer, 8, root.fan)

        Rectangle {
            id: boxFill
            anchors.fill: parent
            topLeftRadius: root.listDown ? box.outer : box.inner
            topRightRadius: root.listDown ? box.outer : box.inner
            bottomLeftRadius: root.listDown ? box.inner : box.outer
            bottomRightRadius: root.listDown ? box.inner : box.outer
            color: root.fill
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            Rectangle {
                anchors.fill: parent
                topLeftRadius: boxFill.topLeftRadius
                topRightRadius: boxFill.topRightRadius
                bottomLeftRadius: boxFill.bottomLeftRadius
                bottomRightRadius: boxFill.bottomRightRadius
                visible: root.pt < 0.999
                color: Settings.layoutColor
                opacity: 1 - root.pt
            }
        }

        HoverHandler {
            id: boxHover
            onHoveredChanged: {
                if (!hovered)
                    return
                root.pinned = false
                if (root.queue.length > 0)
                    root.fanned = true
                else
                    root.expanded = true
            }
        }

        SwipeArea {
            anchors.fill: parent
            notif: root.lead
            onTapped: button => {
                const n = root.lead
                if (root.waiting > 0) {
                    root.clickRow(n, button)
                } else if (button === Qt.MiddleButton) {
                    root.closeNotif(n)
                } else {
                    root.expanded = !root.expanded
                    root.pinned = root.expanded
                    if (root.expanded)
                        pinTimer.restart()
                }
            }
        }

        Item {
            id: content
            readonly property real s: box.width / Math.max(1, root.boxW)
            width: root.boxW
            height: root.boxH
            transformOrigin: Item.TopLeft
            scale: content.s
            x: root.across ? (root.toRight ? 0 : box.width - root.boxW * content.s) : (box.width - root.boxW * content.s) / 2
            y: (box.height - root.boxH * content.s) / 2

            Face {
                id: leadFace
                notif: root.lead
                m: root.m
                rk: root.fan
                fade: root.swap * root.showT
                avatarShown: root.pt >= 0.999
                onShadeClicked: root.toShade(root.lead, box)
            }
        }
    }

    Item {
        id: flyLayer
        z: 4
        visible: box.visible && root.pt < 0.999
        x: box.x
        y: box.y

        readonly property real s0: Math.max(12, Math.min(root.src.width, root.src.height) * 0.7)

        Item {
            x: root.lerp((root.src.width - flyLayer.s0) / 2, leadFace.avX, root.pt)
            y: root.lerp((root.src.height - flyLayer.s0) / 2, leadFace.avY, root.pt)
            width: root.lerp(flyLayer.s0, leadFace.avS, root.pt)
            height: width

            MaterialIconSymbol {
                anchors.centerIn: parent
                visible: root.heroK < 0.999
                opacity: 1 - root.heroK
                content: "notifications_active"
                iconSize: Math.round(parent.width * 0.8)
                customColor: Colors.primary
            }

            Avatar {
                anchors.fill: parent
                opacity: root.heroK * root.swap
                notif: root.lead
                box: parent.width
                res: 88
                noImage: leadFace.hero
                tile: root.critical ? Colors.error : Colors.primaryContainer
                tileInk: root.critical ? Colors.errorText : Colors.primaryContainerText
            }
        }
    }

    Column {
        id: deckCol
        z: 2
        visible: root.t > 0.001 && root.queue.length > 0
        width: box.width
        spacing: root.lerp(7 - root.capH, 3, root.fan)
        x: root.baseX
        y: root.listDown ? box.y + box.height + root.lerp(7 - root.capH, 3, root.fan)
                         : box.y - deckCol.height - root.lerp(7 - root.capH, 3, root.fan)
        opacity: root.showT

        HoverHandler {
            id: deckHover
            onHoveredChanged: {
                if (!hovered)
                    return
                root.pinned = false
                root.fanned = true
            }
        }

        Repeater {
            id: deckRep
            model: ScriptModel {
                values: root.listDown ? root.queue : root.queue.slice().reverse()
            }

            delegate: Item {
                id: qi
                required property var modelData
                required property int index
                readonly property Item card: qiCard
                readonly property int step: root.listDown ? qi.index : root.queue.length - 1 - qi.index
                readonly property bool last: qi.step === root.queue.length - 1
                readonly property bool crit: qi.modelData?.isCritical ?? false
                readonly property real ft: root.rowFan(qi.step)
                property real rm: root.openN === qi.modelData ? 1 : 0
                Behavior on rm {
                    NumberAnimation {
                        duration: M3Motion.spatialDuration("default")
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
                    }
                }
                readonly property real fullH: qiFace.height
                onFullHChanged: if (root.openN === qi.modelData) root.openExtra = Math.max(root.openExtra, qi.fullH - root.rowH)
                readonly property real peekH: qi.step < 2 ? root.capH : 0
                readonly property real near: root.lerp(22, 8, qi.ft)
                readonly property real far: root.lerp(22, qi.last ? 24 + 4 * qi.rm : 8, qi.ft)
                property bool leaving: false
                property real flingX: 0
                property real keep: 1
                property real lift: 0
                property real enterFade: 1
                readonly property real followX: qi.leaving ? 0 : root.follow(qi.step)
                property real sx: qi.followX
                Behavior on sx {
                    enabled: root.dragN === null && !qi.leaving
                    SpringAnimation {
                        spring: Appearance.motion.swipeSpring
                        damping: Appearance.motion.swipeDamping
                        mass: Appearance.motion.swipeMass
                        epsilon: 0.4
                    }
                }
                readonly property real off: qi.sx + qi.flingX
                z: -qi.step
                width: deckCol.width
                height: root.lerp(qi.peekH, qiFace.height, qi.ft) * qi.keep
                clip: qi.keep < 0.999
                opacity: (qi.step < 2 ? 1 : qi.ft) * qi.enterFade * (1 - Math.min(1, Math.abs(qi.off) / Math.max(1, qi.width)))

                Component.onCompleted: if (root.t > 0.5 && root.fan > 0.5) enterAnim.start()

                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation { target: qi; property: "keep"; from: 0; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
                    NumberAnimation { target: qi; property: "lift"; from: -14; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
                    NumberAnimation { target: qi; property: "enterFade"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
                }

                Connections {
                    target: root
                    function onLeaveRequested(n, toRight, delay) {
                        if (n !== qi.modelData || qi.leaving)
                            return
                        const fling = delay >= 0
                        flingTo.from = qi.sx
                        flingTo.to = !fling ? qi.sx : toRight ? qi.width + 48 : -(qi.width + 48)
                        flingTo.duration = fling ? 220 : 0
                        flingPause.duration = Math.max(0, delay)
                        qi.leaving = true
                        leaveSeq.start()
                    }
                }

                SequentialAnimation {
                    id: leaveSeq
                    PauseAnimation { id: flingPause }
                    NumberAnimation { id: flingTo; target: qi; property: "flingX"; duration: 220; easing.type: Easing.InCubic }
                    NumberAnimation { target: qi; property: "keep"; to: 0; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1] }
                    ScriptAction { script: root.dismiss(qi.modelData) }
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: qiCard
                    width: root.lerp(root.capW - 28 * (qi.step + 1), qiFace.width, qi.ft)
                    height: root.lerp(qi.peekH, qiFace.height, qi.ft)
                    x: (qi.width - qiCard.width) / 2 + qi.off
                    transform: Translate { y: qi.lift }
                    topLeftRadius: root.listDown ? qi.near : qi.far
                    topRightRadius: root.listDown ? qi.near : qi.far
                    bottomLeftRadius: root.listDown ? qi.far : qi.near
                    bottomRightRadius: root.listDown ? qi.far : qi.near
                    color: root.mix(qi.step === 0 ? Colors.surfaceContainerHigh : Colors.surfaceContainerHighest,
                                    qi.crit ? Colors.errorContainer : Colors.surfaceContainerLowest, qi.ft)
                    clip: true

                    SwipeArea {
                        anchors.fill: parent
                        notif: qi.modelData
                        swipeable: root.fan > 0.5
                        onTapped: button => {
                            if (root.fan < 0.5)
                                root.fanned = true
                            else
                                root.clickRow(qi.modelData, button)
                        }
                    }

                    Face {
                        id: qiFace
                        notif: qi.modelData
                        m: qi.rm
                        rk: 1
                        ring: false
                        fade: Math.max(0, Math.min(1, (qi.ft - 0.45) / 0.55))
                        onShadeClicked: root.toShade(qi.modelData, qiCard)
                    }
                }
            }
        }
    }

    Rectangle {
        id: clearBtn
        z: 2
        visible: root.t > 0.001 && root.fan > 0.01 && root.queue.length > 0
        opacity: Math.max(0, (root.fan - 0.5) * 2) * root.showT * root.clearK
        width: clearText.implicitWidth + 32
        height: 36
        radius: 18
        x: root.baseX + box.width - width
        y: root.listDown ? deckCol.y + deckCol.height + 8 : deckCol.y - height - 8
        color: clearMa.containsMouse ? Colors.surfaceContainer : Colors.surfaceContainerLowest
        Behavior on color { EffectsColorAnim { speed: "fast" } }

        CustomText {
            id: clearText
            anchors.centerIn: parent
            content: "Dismiss all"
            size: 13
            weight: 600
            customColor: Colors.primary
        }

        HoverHandler { id: clearHover }

        MouseArea {
            id: clearMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismissAll()
        }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        z: 2
        visible: clearBtn.visible && root.hiddenN > 0
        opacity: clearBtn.opacity
        width: moreText.implicitWidth + 28
        height: 36
        radius: 18
        x: root.baseX
        y: clearBtn.y
        color: Colors.surfaceContainerLowest

        CustomText {
            id: moreText
            anchors.centerIn: parent
            content: "+" + root.hiddenN + " more"
            size: 13
            weight: 600
            customColor: Colors.surfaceVariantText
        }
    }
}
