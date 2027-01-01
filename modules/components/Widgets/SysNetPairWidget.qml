import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "sysNetPair"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1355, 165)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.width < 300
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Grid {
            id: pair
            anchors.fill: parent
            anchors.margins: 16
            columns: root.portrait ? 1 : 2
            spacing: 3
            readonly property real across: Math.min(width, height)
            readonly property real along: Math.max(width, height) - spacing

            Repeater {
                model: [{ icon: "arrow_downward", bps: sys.down, word: "down", share: root.portrait ? 1.1 : 1.25 },
                        { icon: "arrow_upward", bps: sys.up, word: "up", share: 1 }]

                Rectangle {
                    id: half
                    required property var modelData
                    required property int index
                    readonly property bool main: half.index === 0
                    readonly property real length: pair.along * half.modelData.share / (root.portrait ? 2.1 : 2.25)
                    readonly property real headR: half.main ? pair.across / 2 : 8
                    readonly property real tailR: half.main ? 8 : pair.across / 2
                    readonly property color ink: half.main ? Colors.primaryText : Colors.surfaceText
                    width: root.portrait ? pair.across : half.length
                    height: root.portrait ? half.length : pair.across
                    color: half.main ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: half.headR
                    bottomLeftRadius: root.portrait ? half.tailR : half.headR
                    topRightRadius: root.portrait ? half.headR : half.tailR
                    bottomRightRadius: half.tailR

                    MaterialIconSymbol {
                        id: arrow
                        x: root.portrait ? (half.width - width) / 2 : root.narrow ? 9 : half.main ? 14 : 12
                        y: root.portrait ? (half.height - height - speed.height) / 2 : (half.height - height) / 2
                        content: half.modelData.icon
                        iconSize: root.narrow ? 16 : 22
                        customColor: half.main ? Colors.primaryText : Colors.surfaceVariantText
                    }

                    Column {
                        id: speed
                        x: root.portrait ? 0 : arrow.x + arrow.width + (root.narrow ? 3 : 6)
                        y: root.portrait ? arrow.y + arrow.height : (half.height - height) / 2
                        width: root.portrait ? half.width : implicitWidth

                        CustomText {
                            width: root.portrait ? half.width : implicitWidth
                            horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                            content: sys.speedValue(half.modelData.bps)
                            family: root.display
                            renderType: Text.QtRendering
                            size: root.portrait ? 18 : root.narrow ? 16 : 20
                            weight: 400
                            customColor: half.ink
                        }

                        CustomText {
                            width: root.portrait ? half.width : implicitWidth
                            horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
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
