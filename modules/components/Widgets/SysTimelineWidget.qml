import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysTimeline"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(145, 385)
    readonly property int slotCount: Math.max(10, Math.min(30, Math.floor((width - 32) / 12.9)))
    readonly property var bars: {
        const h = sys.cpuHist ?? []
        return h.slice(Math.max(0, h.length - root.slotCount))
    }

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        CustomText {
            id: value
            x: root.px(20)
            y: root.px(16)
            content: sys.cpu + "%"
            family: root.display
            renderType: Text.QtRendering
            size: root.px(44)
            weight: 400
        }

        Column {
            anchors.left: value.right
            anchors.leftMargin: root.px(12)
            anchors.verticalCenter: value.verticalCenter
            spacing: 1

            CustomText {
                content: "CPU"
                size: root.px(15)
                weight: 500
            }
            CustomText {
                visible: !root.compact
                content: sys.temp > 0 ? sys.cpuName + " · " + sys.temp + "°" : sys.cpuName
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: root.px(18)
            y: root.px(20)
            visible: !root.compact
            content: {
                const s = root.slotCount * 4
                return "last " + (s % 60 === 0 ? (s / 60) + " min" : s + " s")
            }
            size: root.px(12)
            customColor: Colors.surfaceVariantText
        }

        Item {
            id: chart
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.px(16)
            height: card.height - root.px(16) - root.px(76)

            readonly property int slots: root.slotCount
            readonly property real gap: root.px(3)
            readonly property real barW: (width - gap * (slots - 1)) / slots
            readonly property real peak: Math.max(0.5, ...root.bars)

            Repeater {
                model: root.bars

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: bar
                    required property real modelData
                    required property int index

                    readonly property bool latest: bar.index === root.bars.length - 1

                    x: (chart.slots - root.bars.length + bar.index) * (chart.barW + chart.gap)
                    width: chart.barW
                    height: Math.max(8, Math.round(chart.height * Math.min(1, bar.modelData / chart.peak)))
                    y: chart.height - height
                    radius: Math.min(5, width / 2)
                    color: bar.latest ? Colors.primary : Colors.secondaryContainer
                }
            }
        }
    }
}
