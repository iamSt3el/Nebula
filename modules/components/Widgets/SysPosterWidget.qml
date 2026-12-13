import Quickshell.Widgets
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "sysPoster"
    tile: WidgetSizes.tall
    defaultPos: Qt.point(805, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(3, 4)
    readonly property color ink: Colors.tertiaryContainerText
    readonly property var facts: [
        { label: "Memory", value: sys.mem }, { label: "GPU", value: sys.gpu }, { label: "Disk", value: sys.disk }
    ]

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        color: Colors.tertiaryContainer

        ClippingRectangle {
            anchors.fill: parent
            radius: card.radius
            color: "transparent"

            MaterialShapes.ShapeCanvas {
                x: card.width - width * 0.6
                y: -height * 0.38
                width: card.width * 0.95
                height: width
                roundedPolygon: "cookie4"
                color: Qt.alpha(root.ink, 0.1)
            }
        }

        Row {
            x: 18
            y: 16
            spacing: 6

            MaterialIconSymbol {
                anchors.verticalCenter: parent.verticalCenter
                content: "memory"
                iconSize: 18
                fill: 1
                customColor: root.ink
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "CPU"
                size: 13
                weight: 700
                font.letterSpacing: 0.6
                customColor: root.ink
            }
        }

        Column {
            id: list
            opacity: root.height >= 280 ? 1 : 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 14
            spacing: 3

            Repeater {
                model: root.facts

                Rectangle {
                    id: fact
                    required property var modelData
                    required property int index

                    width: list.width
                    height: 32
                    color: Qt.alpha(root.ink, 0.12)
                    topLeftRadius: fact.index === 0 ? 14 : 5
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: fact.index === root.facts.length - 1 ? 14 : 5
                    bottomRightRadius: bottomLeftRadius

                    CustomText {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        content: fact.modelData.label
                        size: 13
                        customColor: root.ink
                    }
                    CustomText {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        content: fact.modelData.value + "%"
                        size: 13
                        weight: 700
                        customColor: root.ink
                    }
                }
            }
        }

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: root.height >= 280 ? list.top : parent.bottom
            anchors.leftMargin: 18
            anchors.rightMargin: 14
            anchors.bottomMargin: root.height >= 280 ? 12 : 16

            CustomText {
                content: sys.cpu + "%"
                family: root.display
                renderType: Text.QtRendering
                size: 68
                weight: 400
                lineHeight: 0.92
                customColor: root.ink
            }
            CustomText {
                width: parent.width
                content: sys.temp > 0 ? sys.cpuName + " at " + sys.temp + "°" : sys.cpuName
                size: 15
                weight: 700
                customColor: root.ink
            }
        }
    }
}
