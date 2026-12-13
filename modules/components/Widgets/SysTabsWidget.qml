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
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(5, 3)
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
            x: 14
            y: 14
            width: parent.width - 28
            height: 40
            spacing: 3

            Repeater {
                model: (root.slots ?? []).length

                Rectangle {
                    id: tab
                    readonly property var entry: (root.slots ?? [])[tab.index] ?? ({})
                    required property int index

                    readonly property bool on: tab.index === root.sel
                    readonly property real inner: tabArea.pressed ? 4 : 8
                    readonly property real leftR: tab.on || tab.index === 0 ? 20 : tab.inner
                    readonly property real rightR: tab.on || tab.index === root.slots.length - 1 ? 20 : tab.inner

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
                        content: root.narrow ? tab.entry.brief : tab.entry.label
                        size: 13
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
            x: root.narrow ? 16 : 20
            width: root.narrow ? 64 : 104
            height: width
            anchors.top: tabs.bottom
            anchors.topMargin: root.narrow ? 12 : Math.round((card.height - tabs.y - tabs.height - height) / 2)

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
            anchors.left: badge.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: badge.verticalCenter
            spacing: 2

            CustomText {
                content: root.cur.value
                family: root.display
                renderType: Text.QtRendering
                size: root.narrow ? 34 : 48
                weight: 400
            }
            CustomText {
                width: parent.width
                visible: !root.narrow
                content: root.cur.line1
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                visible: content !== "" && !root.narrow
                content: root.cur.line2
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.narrow
            x: 16
            width: parent.width - 32
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            content: root.cur.line1
            size: 13
            weight: 500
        }
    }
}
