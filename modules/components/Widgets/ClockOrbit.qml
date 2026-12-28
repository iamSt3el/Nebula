pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(3))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(5, 5)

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

            OrbitDial {
                anchors.fill: parent
                hour: t.hour
                minute: parseInt(t.minute)
                ink: t.accent
                badge: t.accentTertiary
                badgeText: t.lightScheme ? Colors.inverseSurface : Colors.tertiaryText
                animated: !root.preview

                Behavior on badge { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Behavior on ink { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Behavior on badgeText { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            }
        }
    }
}
