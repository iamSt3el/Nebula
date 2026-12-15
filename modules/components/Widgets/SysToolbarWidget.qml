import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "sysToolbar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 55)
    resizable: true
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: height / 2

        Item {
            id: badge
            x: 12
            width: card.height - 24
            height: width
            anchors.verticalCenter: parent.verticalCenter

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "cookie4"
                color: Colors.primary
            }
            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "memory"
                iconSize: Math.round(badge.width * 0.44)
                fill: 1
                customColor: Colors.primaryText
            }
        }

        CustomText {
            id: value
            anchors.left: badge.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            content: sys.cpu + "%"
            family: root.display
            renderType: Text.QtRendering
            size: 38
            weight: 400
        }

        Row {
            id: pair
            opacity: root.width >= 400 ? 1 : 0
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Repeater {
                model: [{ icon: "memory_alt", value: sys.mem, ink: Colors.primary },
                        { icon: "hard_drive", value: sys.disk, ink: Colors.surfaceVariantText }]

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
                        spacing: 4

                        MaterialIconSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            content: seg.modelData.icon
                            iconSize: 16
                            fill: 1
                            customColor: seg.modelData.ink
                        }
                        CustomText {
                            anchors.verticalCenter: parent.verticalCenter
                            content: seg.modelData.value + "%"
                            size: 14
                            weight: 600
                        }
                    }
                }
            }
        }

        Column {
            opacity: root.width >= 300 ? 1 : 0
            anchors.left: value.right
            anchors.leftMargin: 12
            anchors.right: root.width >= 400 ? pair.left : parent.right
            anchors.rightMargin: root.width >= 400 ? 8 : 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            CustomText {
                width: parent.width
                content: "CPU"
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                content: sys.temp > 0 ? sys.temp + "° · " + sys.tempWord : sys.cpuName
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
