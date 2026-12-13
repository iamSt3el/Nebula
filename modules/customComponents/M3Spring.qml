import QtQuick
import qs.modules.settings

QtObject {
    id: root

    property real to: 0
    property string speed: "default"
    property real epsilon: 0.001
    property real value: 0
    property real velocity: 0
    readonly property bool settled: !root.driver.running

    property bool _ready: false
    property real damping: -1
    readonly property var _spec: {
        const sp = M3Motion.springSpec(root.speed)
        return root.damping > 0 ? { damping: root.damping, stiffness: sp.stiffness } : sp
    }

    function snap(x) {
        root.driver.stop()
        root.velocity = 0
        root.value = x === undefined ? root.to : x
    }

    function step(dt) {
        const k = root._spec.stiffness
        const c = 2 * root._spec.damping * Math.sqrt(k)
        const t = Math.min(0.05, Math.max(0, dt))
        const n = Math.max(1, Math.ceil(t / 0.002))
        const h = t / n
        let x = root.value
        let v = root.velocity
        for (let i = 0; i < n; i++) {
            v += (-k * (x - root.to) - c * v) * h
            x += v * h
        }
        if (Math.abs(x - root.to) < root.epsilon && Math.abs(v) < root.epsilon * 10) {
            root.snap()
            return
        }
        root.velocity = v
        root.value = x
    }

    onToChanged: {
        if (!root._ready)
            return
        if (M3Motion.speed <= 0) {
            root.snap()
            return
        }
        if (!root.driver.running)
            root.driver.start()
    }

    Component.onCompleted: {
        root.value = root.to
        root._ready = true
    }

    property FrameAnimation driver: FrameAnimation {
        onTriggered: root.step(frameTime)
    }
}
