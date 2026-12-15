import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "weatherTonight"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(585, 275)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(6, 3)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property var slots: wx.tonight
    readonly property bool has: wx.ready && root.slots.length > 0
    readonly property int minT: root.has ? Math.min(...root.slots.map(s => s.temp)) : 0
    readonly property int maxT: root.has ? Math.max(...root.slots.map(s => s.temp)) : 1
    readonly property int drop: wx.tonightLow ? wx.now - wx.tonightLow.temp : 0

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Row {
            opacity: root.has ? 1 : 0
            x: 16
            y: 16
            spacing: 12

            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: (wx.tonightLow ? wx.tonightLow.temp : "") + "°"
                family: root.display
                renderType: Text.QtRendering
                size: 40
                weight: 400
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                CustomText {
                    content: root.narrow ? "Tonight" : "Tonight's low"
                    size: 15
                    weight: 500
                }
                CustomText {
                    content: !wx.tonightLow ? ""
                        : root.narrow ? "low by " + wx.tonightLow.label
                        : root.drop > 0 ? "Cools " + root.drop + "° by " + wx.tonightLow.label
                        : "Around " + wx.tonightLow.label
                    size: 12
                    customColor: Colors.surfaceVariantText
                }
            }
        }

        Row {
            id: bars
            opacity: root.has ? 1 : 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 16
            anchors.bottomMargin: 12
            height: card.height - 92
            spacing: 4

            readonly property real slotW: (width - spacing * (root.slots.length - 1)) / Math.max(1, root.slots.length)

            Repeater {
                model: (root.slots ?? []).length

                Item {
                    id: slot
                    readonly property var entry: (root.slots ?? [])[slot.index] ?? ({})
                    required property int index

                    readonly property bool low: slot.index === wx.tonightLowIndex
                    readonly property real level: (slot.entry.temp - root.minT) / Math.max(1, root.maxT - root.minT)

                    width: bars.slotW
                    height: bars.height

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: bar
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: time.top
                        anchors.bottomMargin: 5
                        height: Math.round(44 + slot.level * (bars.height - 66))
                        color: slot.low ? Colors.primary : Colors.surfaceContainerHigh
                        topLeftRadius: slot.low ? 22 : 16
                        topRightRadius: slot.low ? 22 : 16
                        bottomLeftRadius: slot.low ? 22 : 6
                        bottomRightRadius: slot.low ? 22 : 6

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: slot.low ? Math.round((bar.height - height) / 2) : 9
                            content: slot.entry.temp + "°"
                            size: 13
                            weight: slot.low ? 700 : 600
                            customColor: slot.low ? Colors.primaryText : Colors.surfaceText
                        }
                    }

                    CustomText {
                        id: time
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        content: root.narrow ? wx.short(slot.entry.hour) : slot.entry.label
                        size: 11
                        weight: slot.low ? 600 : 400
                        customColor: slot.low ? Colors.primary : Colors.surfaceVariantText
                    }
                }
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !root.has
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
