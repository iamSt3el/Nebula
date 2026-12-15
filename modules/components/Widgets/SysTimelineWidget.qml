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
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1.5)
    maxSpan: Qt.size(8, 3)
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
            x: 20
            y: 16
            content: sys.cpu + "%"
            family: root.display
            renderType: Text.QtRendering
            size: root.height < 190 ? 32 : 44
            weight: 400
        }

        Column {
            anchors.left: value.right
            anchors.leftMargin: 12
            anchors.verticalCenter: value.verticalCenter
            spacing: 1

            CustomText {
                content: "CPU"
                size: 15
                weight: 500
            }
            CustomText {
                visible: !root.narrow
                content: sys.temp > 0 ? sys.cpuName + " · " + sys.temp + "°" : sys.cpuName
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: 20
            visible: !root.narrow
            content: {
                const s = root.slotCount * 4
                return "last " + (s % 60 === 0 ? (s / 60) + " min" : s + " s")
            }
            size: 12
            customColor: Colors.surfaceVariantText
        }

        Item {
            id: chart
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 16
            height: card.height - 16 - (root.height < 190 ? 62 : 76)

            readonly property int slots: root.slotCount
            readonly property real gap: 3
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
