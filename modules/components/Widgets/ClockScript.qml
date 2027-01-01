import QtQuick
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false

    readonly property bool tilt: SettingsConfig.widgets.clockTilt ?? true
    readonly property string _hand: "Just Another Hand"

    leastK: 0.4
    design: root.compact ? Qt.size(276, 200) : Qt.size(384, 160)

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { rows: [{ key: "clockTilt", label: "Tilt", sub: "Lean the writing a few degrees", def: true }] }
    }

    property real ink: root.preview ? 1 : 0
    SequentialAnimation {
        running: !root.preview
        PauseAnimation { duration: 380 }
        NumberAnimation { target: root; property: "ink"; to: 1; duration: 1300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
    }

    ClockLift {
        anchors.fill: parent
        rotation: root.tilt ? -3 : 0
        Behavior on rotation { SpatialAnim {} }

        MotionEnter {
            x: root.px(8)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(20) + (root.compact ? Math.max(0, (root.height - root.px(200)) / 2) : 0)
            dx: -24
            dy: 0
            animated: !root.preview

            Grid {
                columns: root.compact ? 1 : 2
                verticalItemAlignment: Grid.AlignBottom
                columnSpacing: root.px(18)
                rowSpacing: root.px(-6)

                RollText {
                    text: t.time + (t.ampm !== "" ? " " + t.ampm.toLowerCase() : "")
                    color: t.ink
                    family: root._hand
                    pixelSize: root.px(118)
                    weight: 400
                    lineHeight: 0.8
                    travel: 0
                    animated: !root.preview
                }

                Text {
                    visible: t.showDate
                    bottomPadding: root.px(6)
                    text: (t.weekday.slice(0, 3) + " " + t.day + " " + t.month.slice(0, 3)).toLowerCase()
                    color: t.accentTertiary
                    font.family: root._hand
                    font.pixelSize: root.px(44)
                    renderType: Text.QtRendering
                }
            }
        }

        Shape {
            x: root.px(4)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(4) + (root.compact ? Math.max(0, (root.height - root.px(200)) / 2) : 0)
            width: (root.compact ? 240 : 300) * root.k
            height: root.px(24)
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: t.accentTertiary
                strokeWidth: root.px(5)
                capStyle: ShapePath.RoundCap
                strokeStyle: ShapePath.DashLine
                scale: Qt.size(root.compact ? root.k * 0.8 : root.k, root.k)
                dashPattern: [70, 70]
                dashOffset: 70 * (1 - root.ink)
                PathSvg { path: "M4 14 C 60 4, 120 22, 180 10 S 270 8, 296 12" }
            }
        }
    }
}
