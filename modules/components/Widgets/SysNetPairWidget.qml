import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysNetPair"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1355, 165)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(5, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: height / 2

        Row {
            id: pair
            anchors.fill: parent
            anchors.margins: 16
            spacing: 3

            Repeater {
                model: [{ icon: "arrow_downward", bps: sys.down, word: "down", share: 1.25 },
                        { icon: "arrow_upward", bps: sys.up, word: "up", share: 1 }]

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: half
                    required property var modelData
                    required property int index

                    readonly property bool main: half.index === 0
                    readonly property real endR: pair.height / 2

                    width: (pair.width - pair.spacing) * half.modelData.share / 2.25
                    height: pair.height
                    color: half.main ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: half.main ? half.endR : 8
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: half.main ? 8 : half.endR
                    bottomRightRadius: topRightRadius

                    MaterialIconSymbol {
                        id: arrow
                        x: root.narrow ? 9 : half.main ? 14 : 12
                        anchors.verticalCenter: parent.verticalCenter
                        content: half.modelData.icon
                        iconSize: root.narrow ? 16 : 22
                        customColor: half.main ? Colors.primaryText : Colors.surfaceVariantText
                    }

                    Column {
                        anchors.left: arrow.right
                        anchors.leftMargin: root.narrow ? 3 : 6
                        anchors.verticalCenter: parent.verticalCenter

                        CustomText {
                            content: sys.speedValue(half.modelData.bps)
                            family: root.display
                            renderType: Text.QtRendering
                            size: root.narrow ? 16 : 20
                            weight: 400
                            customColor: half.main ? Colors.primaryText : Colors.surfaceText
                        }
                        CustomText {
                            content: sys.speedUnit(half.modelData.bps) + (root.narrow ? "" : " " + half.modelData.word)
                            size: 11
                            weight: 600
                            customColor: half.main ? Colors.primaryText : Colors.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
