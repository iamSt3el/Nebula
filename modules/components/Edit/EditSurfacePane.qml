import QtQuick
import qs.modules.settings

Item {
    id: pane

    property string mode: ""
    property real radius: 26
    readonly property Item surface: pane.parent ? pane.parent.surfaceItem ?? null : null
    readonly property bool active: pane.surface !== null && pane.surface.open && pane.surface.mode === pane.mode

    width: pane.implicitWidth
    height: pane.implicitHeight
    enabled: pane.active
    visible: pane.opacity > 0.01
    opacity: pane.active ? 1 : 0
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: pane.active ? M3Motion.scaled(80) : 0 }
            NumberAnimation {
                duration: pane.active ? M3Motion.scaled(210) : M3Motion.scaled(80)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: pane.active ? [0.2, 0, 0, 1, 1, 1] : [0.3, 0, 0.8, 0.15, 1, 1]
            }
        }
    }
    property real lift: pane.active ? 0 : 6
    Behavior on lift {
        NumberAnimation {
            duration: M3Motion.scaled(320)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }
    transform: Translate { y: pane.lift }
}
