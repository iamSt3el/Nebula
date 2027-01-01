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
    readonly property bool listed: !root.compact || root.height / root.k >= 280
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
            x: root.px(18)
            y: root.px(16)
            spacing: root.px(6)

            MaterialIconSymbol {
                anchors.verticalCenter: parent.verticalCenter
                content: "memory"
                iconSize: root.px(18)
                fill: 1
                customColor: root.ink
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "CPU"
                size: root.px(13)
                weight: 700
                font.letterSpacing: 0.6
                customColor: root.ink
            }
        }

        Column {
            id: list
            opacity: root.listed ? 1 : 0
            x: root.compact ? root.px(14) : root.width / 2 + root.px(6)
            width: root.width - x - root.px(14)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(14)
            spacing: root.px(3)

            Repeater {
                model: root.facts

                Rectangle {
                    id: fact
                    required property var modelData
                    required property int index

                    width: list.width
                    height: root.px(32)
                    color: Qt.alpha(root.ink, 0.12)
                    topLeftRadius: root.px(fact.index === 0 ? 14 : 5)
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: root.px(fact.index === root.facts.length - 1 ? 14 : 5)
                    bottomRightRadius: bottomLeftRadius

                    CustomText {
                        x: root.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        content: fact.modelData.label
                        size: root.px(13)
                        customColor: root.ink
                    }
                    CustomText {
                        anchors.right: parent.right
                        anchors.rightMargin: root.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        content: fact.modelData.value + "%"
                        size: root.px(13)
                        weight: 700
                        customColor: root.ink
                    }
                }
            }
        }

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: root.listed && root.compact ? list.top : parent.bottom
            anchors.leftMargin: root.px(18)
            anchors.rightMargin: root.compact ? root.px(14) : root.width / 2
            anchors.bottomMargin: root.px(root.listed && root.compact ? 12 : 16)

            CustomText {
                content: sys.cpu + "%"
                family: root.display
                renderType: Text.QtRendering
                size: root.px(root.compact || root.width / root.k >= 400 ? 68 : 58)
                weight: 400
                lineHeight: 0.92
                customColor: root.ink
            }
            CustomText {
                width: parent.width
                content: sys.temp > 0 ? sys.cpuName + " at " + sys.temp + "°" : sys.cpuName
                size: root.px(root.compact || root.width / root.k >= 400 ? 15 : 13)
                weight: 700
                customColor: root.ink
            }
        }
    }
}
