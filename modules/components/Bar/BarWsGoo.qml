import QtQuick
import Quickshell
import qs.modules.utils
import qs.modules.settings

BarWsFace {
    id: goo

    property real head: goo.track.index
    property real rear: goo.track.index
    property real drop: goo.track.index
    Behavior on head {
        enabled: goo.track.seen
        NumberAnimation { duration: M3Motion.scaled(300); easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    }
    Behavior on rear {
        enabled: goo.track.seen
        NumberAnimation { duration: M3Motion.scaled(550); easing.type: Easing.InOutCubic }
    }
    Behavior on drop {
        enabled: goo.track.seen
        NumberAnimation { duration: M3Motion.scaled(780); easing.type: Easing.InOutQuart }
    }

    readonly property real headC: goo.at(goo.head)
    readonly property real rearC: goo.at(goo.rear)
    readonly property real dropC: goo.at(goo.drop)

    Repeater {
        model: goo.track.count
        delegate: BarWsPart {
            id: dot
            required property int index
            readonly property var slot: goo.track.slot(dot.index)
            readonly property real side: (7 + dot.slot.occ) * goo.k
            readonly property real clear: Math.min(Math.abs(dot.mid - goo.headC), Math.abs(dot.mid - goo.rearC), Math.abs(dot.mid - goo.dropC))
            face: goo
            mid: goo.mid(dot.index)
            len: dot.side
            thick: dot.side
            color: Qt.alpha(dot.slot.dotTone, dot.slot.dotTone.a * dot.slot.occ)
            border.width: dot.slot.occupied ? 0 : 1.5 * goo.k
            border.color: dot.slot.dotTone
            opacity: goo.track.clamp01(dot.slot.vis)
                * (1 - goo.track.presence * (1 - goo.track.clamp01((dot.clear / goo.k - 8) / 6)))
        }
    }

    ShaderEffect {
        id: blob
        readonly property real over: 8 * goo.k
        x: goo.turned ? 0 : -blob.over
        y: goo.turned ? -blob.over : 0
        width: goo.turned ? goo.cross : goo.length + blob.over * 2
        height: goo.turned ? goo.length + blob.over * 2 : goo.cross
        visible: opacity > 0.004
        opacity: goo.track.presence

        function ball(c, r) {
            return goo.turned ? Qt.vector4d(goo.cross / 2, c + blob.over, r, 0) : Qt.vector4d(c + blob.over, goo.cross / 2, r, 0)
        }

        readonly property vector2d itemSize: Qt.vector2d(width, height)
        readonly property vector4d b0: blob.ball(goo.headC, 9 * goo.k)
        readonly property vector4d b1: blob.ball(goo.rearC, 7.5 * goo.k)
        readonly property vector4d b2: blob.ball(goo.dropC, 5 * goo.k)
        readonly property color color: Colors.primary
        readonly property real k: 7 * goo.k
        readonly property real neck: Math.max(0, (5.8 - Math.abs(goo.headC - goo.rearC) / goo.k * 0.055) * goo.k)
        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/goo.frag.qsb"))
    }

    BarWsNum {
        face: goo
        mid: goo.headC
        size: 12
        text: goo.track.index + 1
        color: Colors.primaryText
        opacity: goo.track.presence * goo.track.clamp01(1 - Math.abs(goo.headC - goo.goalC) / (8 * goo.k))
    }
}
