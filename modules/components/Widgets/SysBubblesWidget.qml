import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysBubbles"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(1245, 605)
    readonly property real big: Math.max(0.1, sys.memUsed, sys.memCache)
    function dia(v, full, least) { return Math.round(root.k * Math.max(least, full * Math.sqrt(Math.max(0, v) / root.big))) }

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: root.px(10)
            y: root.px(10)
            width: root.dia(sys.memUsed, 104, 64)
            height: width
            radius: width / 2
            color: Colors.primary

            Behavior on width { SpatialAnim {} }

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.gb(sys.memUsed)
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(parent.parent.width >= root.px(90) ? 30 : 22)
                    weight: 400
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "GB used"
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.primaryText
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            width: root.dia(sys.memCache, 96, 56)
            height: width
            x: card.width - width - root.px(10)
            y: card.height - height - root.px(10)
            radius: width / 2
            color: Colors.secondaryContainer

            Behavior on width { SpatialAnim {} }

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.gb(sys.memCache)
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(parent.parent.width >= root.px(84) ? 24 : 18)
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "cache"
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            width: Math.min(root.px(52), root.dia(sys.memFree, 96, 38))
            height: width
            x: card.width - width - root.px(20)
            y: root.px(20)
            radius: width / 2
            color: Colors.surfaceContainerHigh

            CustomText {
                anchors.centerIn: parent
                content: sys.gb(sys.memFree)
                size: root.px(12)
                weight: 700
            }
        }

        Column {
            x: root.px(18)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(14)

            CustomText {
                content: "Memory"
                size: root.px(13)
                weight: 500
            }
            CustomText {
                content: sys.gb(sys.memTotal) + " GB"
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
