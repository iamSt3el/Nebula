import QtQuick
import QtQuick.Shapes
import qs.modules.utils

BarWsFace {
    id: vf

    Repeater {
        model: vf.track.count
        delegate: BarWsNum {
            id: digit
            required property int index
            readonly property var slot: vf.track.slot(digit.index)
            face: vf
            mid: vf.mid(digit.index)
            strong: digit.slot.lit > 0.5
            text: digit.index + 1
            color: vf.track.mix(digit.slot.numTone, Colors.primary, digit.slot.lit)
            opacity: vf.track.clamp01(digit.slot.vis)
        }
    }

    Shape {
        id: frame
        readonly property real along: (21 - 6 * vf.track.travel) * vf.k
        readonly property real across: (24 - 6 * vf.track.travel) * vf.k
        readonly property real head: vf.at(vf.track.pos)
        readonly property real hw: (vf.turned ? frame.across : frame.along) / 2
        readonly property real hh: (vf.turned ? frame.along : frame.across) / 2
        x: vf.turned ? vf.cross / 2 : frame.head
        y: vf.turned ? frame.head : vf.cross / 2
        opacity: vf.track.presence
        visible: opacity > 0.004
        preferredRendererType: Shape.CurveRenderer

        function corner(sx, sy) {
            const r = 3.5 * vf.k
            const l = 6 * vf.k
            const x = frame.hw
            const y = frame.hh
            return "M" + sx * (x - l) + " " + sy * y + "L" + sx * (x - r) + " " + sy * y
                + "Q" + sx * x + " " + sy * y + " " + sx * x + " " + sy * (y - r)
                + "L" + sx * x + " " + sy * (y - l)
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Colors.primary
            strokeWidth: 2 * vf.k
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: frame.corner(-1, -1) + frame.corner(1, -1) + frame.corner(-1, 1) + frame.corner(1, 1) }
            Behavior on strokeColor { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        }
    }
}
