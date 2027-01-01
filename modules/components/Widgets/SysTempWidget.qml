import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root

    configKey: "sysTemp"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(1))
    defaultPos: Qt.point(1685, 385)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool metered: Math.max(root.width, root.height) >= (root.portrait ? 300 : 400)
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Item {
            id: badge
            x: 12
            y: 12
            width: Math.min(card.width, card.height) - 24
            height: width

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "sunny"
                color: Colors.primary
            }

            CustomText {
                anchors.centerIn: parent
                content: sys.temp + "°"
                family: root.display
                renderType: Text.QtRendering
                size: 22
                weight: 400
                customColor: Colors.primaryText
            }
        }

        Column {
            readonly property real top0: badge.y + badge.height
            x: root.portrait ? 14 : badge.x + badge.width + 12
            y: root.portrait ? top0 + (card.height - 16 - top0 - height) / 2 : (card.height - height) / 2
            width: root.portrait ? card.width - 28 : card.width - x - (root.metered ? 28 : 16)
            spacing: root.metered ? 8 : 2

            Repeater {
                model: [{ part: "CPU", word: sys.tempWord, temp: sys.temp, main: true },
                        { part: "GPU", word: "", temp: sys.gpuTemp, main: false }]

                Grid {
                    id: line
                    required property var modelData
                    width: parent.width
                    visible: line.modelData.temp > 0 || line.modelData.main
                    columns: root.portrait || !root.metered ? 1 : 2
                    rowSpacing: 5
                    columnSpacing: 14
                    verticalItemAlignment: Grid.AlignVCenter

                    CustomText {
                        width: root.metered && !root.portrait ? 78 : line.width
                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                        content: !line.modelData.main ? "GPU " + line.modelData.temp + "°"
                            : root.portrait ? "CPU " + line.modelData.word : "CPU, " + line.modelData.word
                        size: line.modelData.main ? (root.portrait ? 12 : 15) : 12
                        weight: line.modelData.main ? 500 : 400
                        customColor: line.modelData.main ? Colors.surfaceText : Colors.surfaceVariantText
                    }

                    MeterSplitTrack {
                        visible: root.metered
                        width: root.portrait ? line.width : line.width - 92
                        height: 8
                        value: Math.max(0, line.modelData.temp - 20) / 80
                        color: line.modelData.temp >= 85 ? Colors.error : line.modelData.main ? Colors.primary : Colors.tertiary
                        trackColor: Colors.surfaceContainerHighest
                    }
                }
            }
        }
    }
}
