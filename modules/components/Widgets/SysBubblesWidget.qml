import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysBubbles"
    tile: WidgetSizes.small
    defaultPos: Qt.point(1245, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(3, 3)
    readonly property real big: Math.max(0.1, sys.memUsed, sys.memCache)
    readonly property real k: Math.min(width, height) / 200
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
            x: 10
            y: 10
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
                    size: parent.parent.width >= 90 ? 30 : 22
                    weight: 400
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "GB used"
                    size: 11
                    weight: 600
                    customColor: Colors.primaryText
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            width: root.dia(sys.memCache, 96, 56)
            height: width
            x: card.width - width - 10
            y: card.height - height - 10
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
                    size: parent.parent.width >= 84 ? 24 : 18
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "cache"
                    size: 11
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            width: Math.min(52, root.dia(sys.memFree, 96, 38))
            height: width
            x: card.width - width - 20
            y: 20
            radius: width / 2
            color: Colors.surfaceContainerHigh

            CustomText {
                anchors.centerIn: parent
                content: sys.gb(sys.memFree)
                size: 12
                weight: 700
            }
        }

        Column {
            x: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14

            CustomText {
                content: "Memory"
                size: 13
                weight: 500
            }
            CustomText {
                content: sys.gb(sys.memTotal) + " GB"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
