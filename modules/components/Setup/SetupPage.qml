import QtQuick
import qs.modules.settings

Item {
    id: root

    property bool shown: false

    visible: root.opacity > 0.001
    enabled: root.shown
    opacity: 0
    transform: Translate { id: slide }

    Component.onCompleted: root.opacity = root.shown ? 1 : 0

    onShownChanged: {
        enter.stop()
        leave.stop()
        if (root.shown)
            enter.start()
        else
            leave.start()
    }

    SequentialAnimation {
        id: enter

        PropertyAction { target: slide; property: "x"; value: 32 }
        PauseAnimation { duration: M3Motion.scaled(90) }
        ParallelAnimation {
            NumberAnimation { target: root; property: "opacity"; to: 1; duration: M3Motion.scaled(210); easing.type: Easing.OutCubic }
            NumberAnimation { target: slide; property: "x"; to: 0; duration: M3Motion.scaled(360); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
        }
    }

    NumberAnimation {
        id: leave

        target: root
        property: "opacity"
        to: 0
        duration: M3Motion.scaled(90)
    }
}
