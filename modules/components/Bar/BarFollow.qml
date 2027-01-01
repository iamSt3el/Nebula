import QtQuick

FrameAnimation {
    id: root

    property real live: 0
    property bool following: false
    property bool springing: false
    readonly property bool moving: root.springing || rest.running
    property real shown: 0
    property real off: 0
    property real vel: 0
    property real seen: 0
    property real movedAt: 0
    property Timer restTimer: Timer {
        id: rest
        interval: 150
    }

    function begin() {
        root.off = 0
        root.vel = 0
        root.movedAt = 0
        root.springing = false
        root.seen = root.live
        root.shown = root.live
        root.following = true
    }

    function end() {
        root.springing = false
        rest.stop()
        root.following = false
        root.off = 0
        root.vel = 0
    }

    onLiveChanged: {
        if (!root.following)
            return
        const step = root.live - root.seen
        const now = Date.now()
        const flowing = now - root.movedAt < 120
        root.seen = root.live
        root.movedAt = now
        rest.restart()
        if (Math.abs(step) > 6 && !flowing) {
            root.off -= step
            root.springing = true
        }
        root.shown = Math.max(0, root.live + root.off)
    }

    running: root.following && root.springing
    onTriggered: {
        let x = root.off
        let v = root.vel
        const w = 20
        const n = 3
        const dt = Math.min(root.frameTime, 1 / 30) / n
        for (let i = 0; i < n; i++) {
            v += (-w * w * x - 2 * w * v) * dt
            x += v * dt
        }
        const done = Math.abs(x) < 0.25 && Math.abs(v) < 2
        root.vel = done ? 0 : v
        root.off = done ? 0 : x
        root.shown = Math.max(0, root.live + root.off)
        if (done)
            root.springing = false
    }
}
