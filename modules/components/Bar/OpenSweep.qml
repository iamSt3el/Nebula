import QtQuick
import qs.modules.settings

Item {
    id: root

    property real value: 0
    property int duration: 900
    property int delay: 120

    function replay() {
        sweepAnim.stop()
        root.value = 0
        sweepAnim.start()
    }

    width: 0
    height: 0
    onVisibleChanged: {
        if (root.visible) {
            root.replay()
        } else {
            sweepAnim.stop()
            root.value = 0
        }
    }
    Component.onCompleted: if (root.visible) root.replay()

    SequentialAnimation {
        id: sweepAnim
        PauseAnimation { duration: M3Motion.scaled(root.delay) }
        NumberAnimation {
            target: root
            property: "value"
            to: 1
            duration: M3Motion.scaled(root.duration)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
        }
    }
}
