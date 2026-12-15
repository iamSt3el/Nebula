import QtQuick
import qs.modules.utils
import qs.modules.settings

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property Item target: null
    property real track: 0
    property real radiusOverride: -1
    property real inset: 0
    property bool enabledGlide: Settings.hoverGlide
    property int clearDelay: 70
    property real lean: 0
    property real leanRadius: -1
    property bool leanVertical: false

    readonly property bool engaged: root.enabledGlide
    readonly property bool targetUsable: !!root.target && root.target.enabled && root.target.visible

    readonly property rect targetRect: {
        const t = root.target
        if (!t || !root.parent || root.track !== root.track || root.parent.width < 0)
            return Qt.rect(0, 0, 0, 0)
        let moved = 0
        for (let p = t; p && p !== root.parent; p = p.parent)
            moved += p.x + p.y + p.width + p.height
        return moved === moved ? root.measure() : Qt.rect(0, 0, 0, 0)
    }
    property rect last: Qt.rect(0, 0, 0, 0)
    property real lastRadius: 0
    readonly property bool travelling: root.opacity > 0.05
    readonly property bool live: root.target !== null && root.target.moving === true
    property Item placedFor: null
    property real ox: 0
    property real oy: 0
    property real ow: 0
    property real oh: 0

    function hover(item, on) {
        if (on && root.enabledGlide) {
            clearTimer.stop()
            root.target = item
        } else if (root.target === item) {
            clearTimer.restart()
        }
    }

    function clear() {
        clearTimer.stop()
        root.target = null
    }

    function measure() {
        if (!root.target || !root.parent)
            return Qt.rect(0, 0, 0, 0)
        const t = root.target
        const box = Qt.rect(root.inset, root.inset, Math.max(0, t.width - 2 * root.inset), Math.max(0, t.height - 2 * root.inset))
        if (root.lean !== 0 && t.parent)
            return t.parent.mapToItem(root.parent, Qt.rect(t.x + box.x, t.y + box.y, box.width, box.height))
        return t.mapToItem(root.parent, box)
    }

    function place(r) {
        if (!root.target)
            return
        if (root.target !== root.placedFor) {
            root.placedFor = root.target
            if (root.travelling) {
                const vx = root.x, vy = root.y, vw = root.width, vh = root.height
                root.last = r
                root.ox = vx - r.x
                root.oy = vy - r.y
                root.ow = vw - r.width
                root.oh = vh - r.height
                oxAnim.restart()
                oyAnim.restart()
                owAnim.restart()
                ohAnim.restart()
            } else {
                oxAnim.stop()
                oyAnim.stop()
                owAnim.stop()
                ohAnim.stop()
                root.ox = 0
                root.oy = 0
                root.ow = 0
                root.oh = 0
                root.last = r
            }
        } else {
            root.last = r
        }
        const half = Math.min(Math.min(r.width, r.height) / 2, root.lean !== 0 && root.leanRadius >= 0 ? root.leanRadius : Infinity)
        const rad = Math.min(half, root.radiusOverride >= 0 ? root.radiusOverride : (root.target.radius ?? half))
        root.lastRadius = rad
        const corner = v => (v === undefined || v === null || v < 0) ? rad : Math.min(half, v)
        root.tl = corner(root.target.topLeftRadius)
        root.tr = corner(root.target.topRightRadius)
        root.br = corner(root.target.bottomRightRadius)
        root.bl = corner(root.target.bottomLeftRadius)
    }

    onEnabledGlideChanged: if (!root.enabledGlide) root.clear()
    onTargetUsableChanged: if (root.target && !root.targetUsable) root.clear()
    onTargetChanged: root.place(root.measure())
    onTargetRectChanged: root.place(root.targetRect)

    FrameAnimation {
        running: root.live && root.visible
        onTriggered: root.place(root.measure())
    }

    SpringAnimation { id: oxAnim; target: root; property: "ox"; to: 0; spring: 4.2; damping: 0.36; epsilon: 0.25 }
    SpringAnimation { id: oyAnim; target: root; property: "oy"; to: 0; spring: 4.2; damping: 0.36; epsilon: 0.25 }
    SpringAnimation { id: owAnim; target: root; property: "ow"; to: 0; spring: 4.2; damping: 0.36; epsilon: 0.25 }
    SpringAnimation { id: ohAnim; target: root; property: "oh"; to: 0; spring: 4.2; damping: 0.36; epsilon: 0.25 }

    property real tl: 0
    property real tr: 0
    property real br: 0
    property real bl: 0
    topLeftRadius: root.tl
    topRightRadius: root.tr
    bottomRightRadius: root.br
    bottomLeftRadius: root.bl
    Behavior on tl { enabled: root.travelling && !root.live; SpringAnimation { spring: 4.2; damping: 0.5; epsilon: 0.25 } }
    Behavior on tr { enabled: root.travelling && !root.live; SpringAnimation { spring: 4.2; damping: 0.5; epsilon: 0.25 } }
    Behavior on br { enabled: root.travelling && !root.live; SpringAnimation { spring: 4.2; damping: 0.5; epsilon: 0.25 } }
    Behavior on bl { enabled: root.travelling && !root.live; SpringAnimation { spring: 4.2; damping: 0.5; epsilon: 0.25 } }

    Timer {
        id: clearTimer
        interval: root.clearDelay
        onTriggered: root.target = null
    }

    x: root.last.x + root.ox
    y: root.last.y + root.oy
    width: Math.max(0, root.last.width + root.ow)
    height: Math.max(0, root.last.height + root.oh)
    radius: root.lastRadius
    antialiasing: true
    transform: Matrix4x4 {
        matrix: root.lean === 0 ? Qt.matrix4x4()
            : root.leanVertical ? Qt.matrix4x4(1, 0, 0, 0, -root.lean, 1, 0, root.lean * root.width / 2, 0, 0, 1, 0, 0, 0, 0, 1)
            : Qt.matrix4x4(1, -root.lean, 0, root.lean * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
    color: Colors.primaryContainer
    opacity: root.target ? 1 : 0
    visible: root.opacity > 0.01

    Behavior on opacity { EffectsAnim { speed: "fast" } }
}
