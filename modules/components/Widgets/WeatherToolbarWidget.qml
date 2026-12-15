import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "weatherToolbar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 165)
    resizable: true
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: height / 2

        Item {
            id: badge
            opacity: wx.ready ? 1 : 0
            x: 12
            width: card.height - 24
            height: width
            anchors.verticalCenter: parent.verticalCenter

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: wx.shape
                color: Colors.primary
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: wx.icon
                iconSize: Math.round(badge.width * 0.46)
                fill: 1
                customColor: Colors.primaryText
            }
        }

        CustomText {
            id: temp
            opacity: wx.ready ? 1 : 0
            anchors.left: badge.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            content: wx.now + "°"
            family: root.display
            renderType: Text.QtRendering
            size: 40
            weight: 400
        }

        Row {
            id: pair
            opacity: wx.ready && root.width >= 300 ? 1 : 0
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Repeater {
                model: [{ icon: "arrow_upward", value: wx.hi, ink: Colors.primary },
                        { icon: "arrow_downward", value: wx.lo, ink: Colors.surfaceVariantText }]

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: seg
                    required property var modelData
                    required property int index

                    width: segRow.implicitWidth + 22
                    height: 44
                    color: Colors.surfaceContainerHigh
                    topLeftRadius: seg.index === 0 ? 22 : 8
                    bottomLeftRadius: seg.index === 0 ? 22 : 8
                    topRightRadius: seg.index === 1 ? 22 : 8
                    bottomRightRadius: seg.index === 1 ? 22 : 8

                    Row {
                        id: segRow
                        anchors.centerIn: parent
                        spacing: 2

                        MaterialIconSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            content: seg.modelData.icon
                            iconSize: 16
                            customColor: seg.modelData.ink
                        }
                        CustomText {
                            anchors.verticalCenter: parent.verticalCenter
                            content: seg.modelData.value + "°"
                            size: 14
                            weight: 600
                        }
                    }
                }
            }
        }

        Column {
            opacity: wx.ready && root.width >= 400 ? 1 : 0
            anchors.left: temp.right
            anchors.leftMargin: 12
            anchors.right: pair.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            CustomText {
                width: parent.width
                content: wx.desc
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                content: "Feels like " + wx.feels + "°"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !wx.ready
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
