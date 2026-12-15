import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysDiskSplit"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(1025, 385)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(8, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: height / 2

        Item {
            id: bar
            anchors.fill: parent
            anchors.margins: 16

            readonly property real usedMin: root.narrow ? 72 : 150
            readonly property real freeW: Math.max(root.narrow ? 58 : 76,
                Math.min(width - 3 - bar.usedMin, (width - 3) * (100 - sys.disk) / 100))

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: used
                width: bar.width - 3 - bar.freeW
                height: parent.height
                color: Colors.primaryContainer
                topLeftRadius: height / 2
                bottomLeftRadius: height / 2
                topRightRadius: 8
                bottomRightRadius: 8

                Behavior on width { SpatialAnim {} }

                MaterialIconSymbol {
                    id: disk
                    visible: !root.narrow
                    width: root.narrow ? 0 : implicitWidth
                    x: root.narrow ? 6 : 18
                    anchors.verticalCenter: parent.verticalCenter
                    content: "hard_drive"
                    iconSize: 24
                    fill: 1
                    customColor: Colors.primaryContainerText
                }
                Column {
                    anchors.left: disk.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter

                    CustomText {
                        width: parent.width
                        content: Math.round(sys.diskUsed) + (root.narrow ? " GB" : " GB used")
                        size: 15
                        weight: 600
                        customColor: Colors.primaryContainerText
                    }
                    CustomText {
                        width: parent.width
                        content: root.narrow ? "used" : "of " + Math.round(sys.diskTotal) + " GB"
                        size: 12
                        customColor: Colors.primaryContainerText
                    }
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.right: parent.right
                width: bar.freeW
                height: parent.height
                color: Colors.primary
                topLeftRadius: 8
                bottomLeftRadius: 8
                topRightRadius: height / 2
                bottomRightRadius: height / 2

                Column {
                    anchors.centerIn: parent

                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: Math.round(sys.diskFree)
                        family: root.display
                        renderType: Text.QtRendering
                        size: 20
                        weight: 400
                        customColor: Colors.primaryText
                    }
                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: "GB free"
                        size: 11
                        weight: 600
                        customColor: Colors.primaryText
                    }
                }
            }
        }
    }
}
