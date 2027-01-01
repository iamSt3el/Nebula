import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "sysDiskSplit"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(1025, 385)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.portrait || root.width < 300
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Item {
            id: bar
            anchors.fill: parent
            anchors.margins: 16
            readonly property real along: Math.max(width, height) - 3
            readonly property real usedMin: root.portrait ? 84 : root.narrow ? 72 : 150
            readonly property real freeMin: root.portrait ? 64 : root.narrow ? 58 : 76
            readonly property real freeLength: Math.max(bar.freeMin,
                Math.min(bar.along - bar.usedMin, bar.along * (100 - sys.disk) / 100))
            readonly property real usedLength: bar.along - bar.freeLength
            readonly property real capR: Math.min(width, height) / 2

            Rectangle {
                id: used
                readonly property bool iconed: root.portrait ? used.height >= 104 : !root.narrow
                width: root.portrait ? bar.width : bar.usedLength
                height: root.portrait ? bar.usedLength : bar.height
                color: Colors.primaryContainer
                topLeftRadius: bar.capR
                bottomLeftRadius: root.portrait ? 8 : bar.capR
                topRightRadius: root.portrait ? bar.capR : 8
                bottomRightRadius: 8
                Behavior on width { enabled: !root.portrait; SpatialAnim {} }
                Behavior on height { enabled: root.portrait; SpatialAnim {} }

                MaterialIconSymbol {
                    id: disk
                    visible: used.iconed
                    x: root.portrait ? (used.width - width) / 2 : 18
                    y: root.portrait ? (used.height - height - 6 - usedText.height) / 2 : (used.height - height) / 2
                    content: "hard_drive"
                    iconSize: 24
                    fill: 1
                    customColor: Colors.primaryContainerText
                }

                Column {
                    id: usedText
                    x: root.portrait ? 2 : used.iconed ? disk.x + disk.width + 10 : 16
                    y: root.portrait && used.iconed ? disk.y + disk.height + 6 : (used.height - height) / 2
                    width: root.portrait ? used.width - 4 : used.width - x - 8

                    CustomText {
                        width: parent.width
                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                        content: Math.round(sys.diskUsed) + (root.narrow ? " GB" : " GB used")
                        size: root.portrait ? 14 : 15
                        weight: 600
                        customColor: Colors.primaryContainerText
                    }

                    CustomText {
                        width: parent.width
                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                        content: root.narrow ? "used" : "of " + Math.round(sys.diskTotal) + " GB"
                        size: 12
                        customColor: Colors.primaryContainerText
                    }
                }
            }

            Rectangle {
                x: bar.width - width
                y: bar.height - height
                width: root.portrait ? bar.width : bar.freeLength
                height: root.portrait ? bar.freeLength : bar.height
                color: Colors.primary
                topLeftRadius: 8
                bottomLeftRadius: root.portrait ? bar.capR : 8
                topRightRadius: root.portrait ? 8 : bar.capR
                bottomRightRadius: bar.capR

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
