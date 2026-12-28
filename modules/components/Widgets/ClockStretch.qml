pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(5), WidgetSizes.span(2))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false
    resizable: true
    minSpan: Qt.size(3, 1)
    maxSpan: Qt.size(8, 3)

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { hasDate: false }
    }

    MotionEnter {
        anchors.fill: parent
        dy: 0
        fromScale: 0.86
        animated: !root.preview

        ClockLift {
            anchors.fill: parent

            StretchDigits {
                anchors.fill: parent
                hour: t.hourPad
                minute: parseInt(t.minute)
                ink: t.ink
                accent: t.accent
                animated: !root.preview

                Behavior on ink { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Behavior on accent { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            }
        }
    }
}
