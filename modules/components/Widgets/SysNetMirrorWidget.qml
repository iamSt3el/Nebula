import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysNetMirror"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(585, 385)
    readonly property int slotCount: Math.max(8, Math.min(34, Math.floor(chart.width / root.k / 7)))
    readonly property var downs: (sys.downHist ?? []).slice(-root.slotCount)
    readonly property var ups: (sys.upHist ?? []).slice(-root.slotCount)
    readonly property real downPeak: Math.max(64 * 1024, ...root.downs)
    readonly property real upPeak: Math.max(16 * 1024, ...root.ups)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Grid {
            id: info
            columns: root.portrait ? 2 : 1
            x: root.px(root.compact ? 16 : 20)
            y: root.portrait ? root.px(16) : (card.height - height) / 2
            width: root.portrait ? card.width - root.px(32) : root.px(root.compact ? 82 : 100)
            rowSpacing: root.px(10)
            columnSpacing: root.px(14)

            Column {
                Row {
                    spacing: root.px(5)
                    CustomText {
                        content: sys.speedValue(sys.down)
                        family: root.display
                        renderType: Text.QtRendering
                        size: root.px(root.compact ? 22 : 28)
                        weight: 400
                        customColor: Colors.primary
                    }
                    CustomText {
                        anchors.baseline: parent.children[0].baseline
                        content: sys.speedUnit(sys.down)
                        size: root.px(12)
                        weight: 600
                        customColor: Colors.primary
                    }
                }
                CustomText {
                    content: "Download"
                    size: root.px(12)
                    customColor: Colors.surfaceVariantText
                }
            }

            Column {
                Row {
                    spacing: root.px(5)
                    CustomText {
                        content: sys.speedValue(sys.up)
                        family: root.display
                        renderType: Text.QtRendering
                        size: root.px(18)
                        weight: 400
                    }
                    CustomText {
                        anchors.baseline: parent.children[0].baseline
                        content: sys.speedUnit(sys.up)
                        size: root.px(12)
                        weight: 600
                    }
                }
                CustomText {
                    content: "Upload"
                    size: root.px(12)
                    customColor: Colors.surfaceVariantText
                }
            }
        }

        Item {
            id: chart
            x: root.portrait ? root.px(16) : info.x + info.width + root.px(14)
            y: root.portrait ? info.y + info.height + root.px(14) : root.px(16)
            width: card.width - x - root.px(16)
            height: card.height - y - root.px(16)

            readonly property int slots: root.slotCount
            readonly property real gap: root.px(3)
            readonly property real barW: (width - gap * (slots - 1)) / slots
            readonly property real upH: Math.round((height - 3) * 0.34)
            readonly property real downH: height - 3 - upH

            Repeater {
                model: root.downs.length

                Item {
                    id: col
                    required property int index

                    x: (chart.slots - root.downs.length + col.index) * (chart.barW + chart.gap)
                    width: chart.barW
                    height: chart.height

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        width: parent.width
                        height: Math.max(3, Math.round(chart.downH * Math.min(1, (root.downs[col.index] ?? 0) / root.downPeak)))
                        y: chart.downH - height
                        radius: Math.min(3, width / 2)
                        color: Colors.primary
                    }
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        width: parent.width
                        y: chart.downH + 3
                        height: Math.max(3, Math.round(chart.upH * Math.min(1, (root.ups[col.index] ?? 0) / root.upPeak)))
                        radius: Math.min(3, width / 2)
                        color: Colors.outline
                    }
                }
            }
        }
    }
}
