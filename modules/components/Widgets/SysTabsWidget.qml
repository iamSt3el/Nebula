import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "sysTabs"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(1025, 55)
    property int sel: 0

    readonly property var slots: [
        { label: "CPU", brief: "CPU", shape: "cookie4", icon: "memory", value: sys.cpu + "%", line1: sys.cpuName,
          line2: (sys.temp > 0 ? sys.temp + "° · " : "") + sys.cores.length + " threads" },
        { label: "Memory", brief: "Mem", shape: "clover4", icon: "memory_alt", value: sys.mem + "%",
          line1: sys.gb(sys.memUsed) + " of " + sys.gb(sys.memTotal) + " GB", line2: sys.gb(sys.memCache) + " GB cache" },
        { label: "GPU", brief: "GPU", shape: "gem", icon: "developer_board", value: sys.gpu + "%", line1: sys.gpuName,
          line2: sys.gpuTemp > 0 ? sys.gpuTemp + "°" : "" }
    ]
    readonly property var cur: root.slots[root.sel]

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Row {
            id: tabs
            x: root.px(14)
            y: root.px(14)
            width: parent.width - root.px(28)
            height: root.px(40)
            spacing: root.px(3)

            Repeater {
                model: (root.slots ?? []).length

                Rectangle {
                    id: tab
                    readonly property var entry: (root.slots ?? [])[tab.index] ?? ({})
                    required property int index

                    readonly property bool on: tab.index === root.sel
                    readonly property real inner: root.px(tabArea.pressed ? 4 : 8)
                    readonly property real leftR: tab.on || tab.index === 0 ? root.px(20) : tab.inner
                    readonly property real rightR: tab.on || tab.index === root.slots.length - 1 ? root.px(20) : tab.inner

                    width: (tabs.width - tabs.spacing * (root.slots.length - 1)) / root.slots.length
                    height: tabs.height
                    color: tab.on ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: tab.leftR
                    bottomLeftRadius: tab.leftR
                    topRightRadius: tab.rightR
                    bottomRightRadius: tab.rightR

                    Behavior on color { EffectsColorAnim {} }
                    Behavior on topLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on topRightRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomRightRadius { SpatialAnim { speed: "fast" } }

                    CustomText {
                        anchors.centerIn: parent
                        content: root.compact ? tab.entry.brief : tab.entry.label
                        size: root.px(13)
                        weight: 600
                        customColor: tab.on ? Colors.primaryText : Colors.surfaceText
                    }

                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        enabled: !root.lifted && !root.preview
                        visible: enabled
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sel = tab.index
                    }
                }
            }
        }

        Item {
            id: badge
            readonly property real top0: tabs.y + tabs.height
            x: root.portrait ? (card.width - width) / 2 : root.px(root.compact ? 16 : 20)
            y: root.portrait ? top0 + Math.max(root.px(10), (card.height - top0 - height - root.px(8) - facts.height) / 2)
                : root.compact ? top0 + root.px(12) : top0 + Math.round((card.height - top0 - height) / 2)
            width: root.px(root.portrait ? 100 : root.compact ? 64 : 104)
            height: width

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: root.cur.shape
                color: Colors.primary
            }
            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.cur.icon
                iconSize: Math.round(badge.width * 0.4)
                fill: 1
                customColor: Colors.primaryText
            }
        }

        Column {
            id: facts
            x: root.portrait ? root.px(12) : badge.x + badge.width + root.px(16)
            y: root.portrait ? badge.y + badge.height + root.px(8) : badge.y + (badge.height - height) / 2
            width: card.width - x - root.px(root.portrait ? 12 : 14)
            spacing: root.px(2)

            CustomText {
                width: parent.width
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.value
                family: root.display
                renderType: Text.QtRendering
                size: root.px(root.portrait ? 42 : root.compact ? 34 : 48)
                weight: 400
            }
            CustomText {
                width: parent.width
                visible: root.portrait || !root.compact
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.line1
                size: root.px(15)
                weight: 500
            }
            CustomText {
                width: parent.width
                visible: content !== "" && (root.portrait || !root.compact)
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.line2
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.compact && !root.portrait
            x: root.px(16)
            width: parent.width - root.px(32)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(14)
            content: root.cur.line1
            size: root.px(13)
            weight: 500
        }
    }
}
