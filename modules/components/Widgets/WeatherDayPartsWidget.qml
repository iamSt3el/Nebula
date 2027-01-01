import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "weatherDayParts"
    tile: WidgetSizes.tall
    defaultPos: Qt.point(1245, 165)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property int active: root.preview ? 1 : wx.partIndex
    readonly property bool low: height / root.k < 280
    readonly property real rowH: Math.max(root.px(28), Math.min(root.px(54), (height - root.px(24) - root.px(96) - 3 * gap) / 3))
    readonly property real gap: root.px(4)

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Column {
            id: list
            opacity: wx.ready ? 1 : 0
            anchors.fill: parent
            anchors.margins: root.px(12)
            spacing: root.gap

            Repeater {
                model: (wx.dayParts ?? []).length

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: part
                    readonly property var entry: (wx.dayParts ?? [])[part.index] ?? ({})
                    required property int index

                    readonly property bool on: part.index === root.active
                    readonly property bool first: part.index === 0
                    readonly property bool last: part.index === wx.dayParts.length - 1

                    width: list.width
                    height: part.on ? list.height - (wx.dayParts.length - 1) * (root.rowH + root.gap) : root.rowH
                    color: part.on ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: root.px(part.on ? 30 : part.first ? 18 : 8)
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: root.px(part.on ? 30 : part.last ? 18 : 8)
                    bottomRightRadius: bottomLeftRadius

                    Item {
                        anchors.fill: parent
                        visible: !part.on

                        MaterialIconSymbol {
                            id: rowIcon
                            x: root.px(14)
                            anchors.verticalCenter: parent.verticalCenter
                            content: part.entry.icon
                            iconSize: root.px(20)
                            fill: 1
                            customColor: Colors.surfaceVariantText
                        }
                        CustomText {
                            anchors.left: rowIcon.right
                            anchors.leftMargin: root.px(10)
                            anchors.verticalCenter: parent.verticalCenter
                            content: part.entry.label
                            size: root.px(14)
                        }
                        CustomText {
                            anchors.right: parent.right
                            anchors.rightMargin: root.px(16)
                            anchors.verticalCenter: parent.verticalCenter
                            content: part.entry.temp + "°"
                            size: root.px(15)
                            weight: 600
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: root.px(14)
                        anchors.leftMargin: root.px(18)
                        anchors.rightMargin: root.px(18)
                        visible: part.on

                        CustomText {
                            content: part.entry.label + " · now"
                            size: root.px(13)
                            weight: 600
                            customColor: Colors.primaryText
                        }
                        MaterialIconSymbol {
                            anchors.right: parent.right
                            content: wx.icon
                            iconSize: root.px(22)
                            fill: 1
                            customColor: Colors.primaryText
                        }
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom

                            CustomText {
                                content: wx.now + "°"
                                family: root.display
                                renderType: Text.QtRendering
                                size: root.px(root.low ? 28 : 44)
                                weight: 400
                                customColor: Colors.primaryText
                            }
                            CustomText {
                                width: parent.width
                                visible: !root.low
                                content: wx.desc
                                size: root.px(12)
                                weight: 500
                                customColor: Colors.primaryText
                            }
                        }
                    }
                }
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !wx.ready
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: root.px(13)
            weight: 600
            customColor: Colors.outline
        }
    }
}
