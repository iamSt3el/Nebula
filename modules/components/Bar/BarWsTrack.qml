import QtQuick
import QtQml
import Quickshell.Hyprland
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: tk

    property Item owner: null
    property bool hideEmpty: false
    property bool needsApps: false

    property var slots: []
    readonly property int count: tk.slots.length
    readonly property int activeIndex: {
        const i = (tk.owner ? tk.owner.activeWsId : -1) - 1
        return i >= 0 && i < (tk.owner ? tk.owner.wsCount : 0) ? i : -1
    }
    readonly property bool present: tk.activeIndex >= 0
    property real presence: tk.present ? 1 : 0
    Behavior on presence { EffectsAnim {} }

    property int hover: -1
    property bool seen: false
    property int index: 0
    property int fromIndex: 0
    property real fromPos: 0
    property real prog: 1
    readonly property real pos: tk.fromPos + (tk.index - tk.fromPos) * tk.prog
    readonly property real travel: Math.sin(Math.PI * tk.clamp01(tk.prog)) * Math.min(1, Math.abs(tk.index - tk.fromPos))
    readonly property string label: String(Math.max(0, Math.min(tk.count - 1, Math.round(tk.pos))) + 1)

    property real lead: tk.index
    property real tail: tk.index
    Behavior on lead {
        enabled: tk.seen
        NumberAnimation { duration: M3Motion.scaled(280); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
    }
    Behavior on tail {
        enabled: tk.seen
        NumberAnimation { duration: M3Motion.scaled(480); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.55, 0, 0.2, 1, 1, 1] }
    }

    signal leaving()

    readonly property color ink: Colors.surfaceText
    readonly property color soft: Colors.surfaceVariantText
    readonly property color dim: Qt.alpha(Colors.outline, 0.68)
    readonly property color far: Qt.alpha(Colors.outline, 0.38)
    readonly property color alert: Colors.error

    function clamp01(v) {
        return Math.max(0, Math.min(1, v))
    }

    function lerp(a, b, t) {
        return a + (b - a) * t
    }

    function mix(a, b, t) {
        const u = tk.clamp01(t)
        const p = Qt.lighter(a, 1)
        const q = Qt.lighter(b, 1)
        return Qt.rgba(p.r + (q.r - p.r) * u, p.g + (q.g - p.g) * u, p.b + (q.b - p.b) * u, p.a + (q.a - p.a) * u)
    }

    function slot(i) {
        return tk.slots[i] ?? blank
    }

    function near(i) {
        return tk.clamp01(1 - Math.abs(tk.pos - i)) * tk.presence
    }

    function follow() {
        const next = tk.activeIndex
        if (next < 0)
            return
        if (!tk.seen) {
            tk.index = next
            tk.fromIndex = next
            tk.fromPos = next
            Qt.callLater(() => tk.seen = true)
            return
        }
        if (next === tk.index)
            return
        const at = tk.pos
        tk.leaving()
        run.stop()
        tk.fromIndex = tk.index
        tk.fromPos = at
        tk.prog = 0
        tk.index = next
        run.start()
    }

    onActiveIndexChanged: tk.follow()
    Component.onCompleted: {
        tk.follow()
        if (tk.needsApps)
            refresh.restart()
    }

    SpatialAnim {
        id: run
        target: tk
        property: "prog"
        from: 0
        to: 1
    }

    function go(slot) {
        if (tk.owner && slot.wsId > 0)
            tk.owner.focusWs(slot.wsId, slot.ws)
    }

    property int aim: -1
    property real wheelSum: 0
    Timer {
        id: aimHold
        interval: 450
        onTriggered: {
            tk.aim = -1
            tk.wheelSum = 0
        }
    }
    Timer {
        id: wheelRest
        interval: 90
    }

    function step(d) {
        const n = tk.count
        if (n === 0)
            return
        const from = tk.aim >= 0 ? tk.aim : tk.activeIndex >= 0 ? tk.activeIndex : tk.index
        for (let j = 1; j <= n; j++) {
            const i = ((from + d * j) % n + n) % n
            const s = tk.slot(i)
            if (!s.shown || s.onOther)
                continue
            if (i === from)
                return
            tk.aim = i
            aimHold.restart()
            tk.go(s)
            return
        }
    }

    function wheel(d) {
        aimHold.restart()
        if (d === 0 || wheelRest.running)
            return
        if (tk.wheelSum * d < 0)
            tk.wheelSum = 0
        tk.wheelSum += d
        if (Math.abs(tk.wheelSum) < 120)
            return
        const way = tk.wheelSum > 0 ? -1 : 1
        tk.wheelSum = 0
        wheelRest.restart()
        tk.step(way)
    }

    property real pulse: 1
    property int wasUrgent: 0
    readonly property int urgentCount: tk.slots.reduce((n, s) => n + (s && s.urgent ? 1 : 0), 0)
    onUrgentCountChanged: {
        if (tk.urgentCount > tk.wasUrgent)
            beat.restart()
        else if (tk.urgentCount === 0)
            beat.stop()
        tk.wasUrgent = tk.urgentCount
    }
    SequentialAnimation {
        id: beat
        loops: 6
        onStopped: tk.pulse = 1
        NumberAnimation { target: tk; property: "pulse"; to: 0; duration: 600; easing.type: Easing.InOutSine }
        NumberAnimation { target: tk; property: "pulse"; to: 1; duration: 600; easing.type: Easing.InOutSine }
    }

    BarWsSlot {
        id: blank
        index: -1
    }

    Instantiator {
        model: tk.owner ? tk.owner.wsCount : 0
        delegate: BarWsSlot {
            track: tk
        }
        onObjectAdded: (index, object) => {
            const next = tk.slots.slice()
            next.splice(index, 0, object)
            tk.slots = next
        }
        onObjectRemoved: (index, object) => tk.slots = tk.slots.filter(s => s !== object)
    }

    Timer {
        id: refresh
        interval: 200
        onTriggered: ServiceWorkspaces.refreshToplevels()
    }
    onNeedsAppsChanged: if (tk.needsApps) refresh.restart()

    Connections {
        target: Hyprland
        enabled: tk.needsApps
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindowv2", "activewindowv2", "workspacev2"].indexOf(event.name) >= 0)
                refresh.restart()
        }
    }
}
