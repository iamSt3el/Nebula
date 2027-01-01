import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false

    readonly property bool showStatus: SettingsConfig.widgets.clockStatus ?? true
    readonly property string _family: SettingsConfig.general.defaultFont ?? "Rubik"

    readonly property bool low: root.compact && root.rows < 3
    leastK: 0.4
    design: root.low ? Qt.size(188, 290) : root.compact ? Qt.size(188, 330) : Qt.size(356, 210)

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { rows: [{ key: "clockStatus", label: "Status line", sub: "Battery, network and weather under the time", def: true }] }
    }

    ClockLift {
        anchors.fill: parent

        ColumnLayout {
            anchors.left: parent.left
            anchors.leftMargin: root.px(4)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(6)
            spacing: 0

            MotionEnter {
                visible: t.showDate
                delay: 220
                dy: 16
                animated: !root.preview

                CustomText {
                    content: (root.compact ? t.weekday.slice(0, 3) + " " + t.day + " " + t.month.slice(0, 3) : t.weekday + ", " + t.day + " " + t.month).toUpperCase()
                    size: root.px(15)
                    weight: 500
                    font.letterSpacing: 3
                    customColor: t.inkVariant
                }
            }

            MotionEnter {
                Layout.topMargin: root.px(6)
                Layout.leftMargin: root.px(-5)
                delay: 60
                dy: 34
                fromScale: 0.96
                animated: !root.preview

                Column {
                    spacing: root.px(-32)
                    RollText {
                        text: root.compact ? t.hourPad : t.time
                        color: t.ink
                        family: root._family
                        pixelSize: root.px(124)
                        weight: 600
                        letterSpacing: -6 * root.k
                        lineHeight: 0.86
                        animated: !root.preview
                    }
                    RollText {
                        visible: root.compact
                        text: t.minute
                        color: t.accent
                        family: root._family
                        pixelSize: root.px(124)
                        weight: 600
                        letterSpacing: -6 * root.k
                        lineHeight: 0.86
                        animated: !root.preview
                    }
                }
            }

            MotionEnter {
                visible: root.showStatus && !root.low
                Layout.topMargin: root.px(14)
                delay: 340
                dy: 16
                animated: !root.preview

                Row {
                    spacing: root.px(18)

                    Row {
                        visible: UPower.displayDevice?.isLaptopBattery ?? false
                        spacing: root.px(6)
                        MaterialIconSymbol { anchors.verticalCenter: parent.verticalCenter; content: ServiceUPower.isCharging ? "battery_android_bolt" : "battery_android_full"; iconSize: root.px(18); customColor: t.accent }
                        CustomText { anchors.verticalCenter: parent.verticalCenter; content: Math.round(ServiceUPower.powerLevel * 100) + "%"; size: root.px(15); weight: 500; customColor: t.inkVariant }
                    }
                    Row {
                        visible: !root.compact
                        spacing: root.px(6)
                        MaterialIconSymbol { anchors.verticalCenter: parent.verticalCenter; content: ServiceNetwork.icon; iconSize: root.px(18); customColor: t.accent }
                        CustomText { anchors.verticalCenter: parent.verticalCenter; content: ServiceNetwork.connectionLabel !== "" ? ServiceNetwork.connectionLabel : "Offline"; size: root.px(15); weight: 500; customColor: t.inkVariant }
                    }
                    Row {
                        visible: Features.weather && ServiceWeather.currentCondition !== null
                        spacing: root.px(6)
                        MaterialIconSymbol { anchors.verticalCenter: parent.verticalCenter; content: Features.weather ? (ServiceWeather.weatherIconPath?.icon ?? "cloud") : "cloud"; iconSize: root.px(18); customColor: t.accent }
                        CustomText { anchors.verticalCenter: parent.verticalCenter; content: Features.weather ? ServiceWeather.temperature : ""; size: root.px(15); weight: 500; customColor: t.inkVariant }
                    }
                }
            }
        }
    }
}
