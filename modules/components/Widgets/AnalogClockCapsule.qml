pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.settings

WidgetHost {
    id: root
    configKey: "analogClock"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(400, 200)
    backdrop: false
    outlined: false

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions {
            hasDate: false
            rows: [{ key: "clockSeconds", label: "Seconds dot", def: true }]
        }
    }

    ClockLift {
        anchors.fill: parent

        CapsuleDial {
            anchors.fill: parent
            hour: t.hour24
            minute: parseInt(t.minute)
            second: t.second
            hourLabel: t.hour
            minuteLabel: t.minute
            showSecond: SettingsConfig.widgets.clockSeconds ?? true
            animated: !root.preview
            hourColor: t.accent
            hourInk: t.lightScheme ? Colors.inverseSurface : Colors.primaryText
            minuteColor: t.accentTertiary
            minuteInk: t.lightScheme ? Colors.inverseSurface : Colors.tertiaryText
            tickColor: t.ink
            secondColor: t.accentTertiary
        }
    }
}
