import QtQuick
import QtQuick.Shapes
import qs.modules.utils

Item {
    id: root

    property real progress: 0.5
    property real thickness: 8
    property real amplitude: 3.2
    property real waves: 15
    property real startAngle: 135
    property real sweep: 270
    property real trackGap: 9
    property color lineColor: Colors.primary
    property color trackColor: Colors.surfaceContainerHighest

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real ringRadius: Math.max(1, Math.min(width, height) / 2 - thickness / 2 - amplitude - 1)
    readonly property real clamped: Math.max(0, Math.min(1, progress))
    readonly property real waveEnd: startAngle + sweep * clamped
    readonly property real trackStart: clamped > 0.001 ? waveEnd + trackGap : startAngle
    readonly property real trackSweep: Math.max(0, startAngle + sweep - trackStart)

    readonly property var wavePoints: {
        const out = []
        const span = root.waveEnd - root.startAngle
        const steps = Math.max(2, Math.round(span / 1.5))
        for (let i = 0; i <= steps; i++) {
            const a = root.startAngle + span * i / steps
            const rad = a * Math.PI / 180
            const r = root.ringRadius + root.amplitude * Math.sin((a - root.startAngle) * Math.PI / 180 * root.waves)
            out.push(Qt.point(root.cx + r * Math.cos(rad), root.cy + r * Math.sin(rad)))
        }
        return out
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.trackSweep > 0.5 ? root.trackColor : "transparent"
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.ringRadius
                radiusY: root.ringRadius
                startAngle: root.trackStart
                sweepAngle: root.trackSweep
            }
        }

        ShapePath {
            strokeColor: root.clamped > 0.001 ? root.lineColor : "transparent"
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: root.wavePoints[0].x
            startY: root.wavePoints[0].y

            PathPolyline {
                path: root.wavePoints
            }
        }
    }
}
