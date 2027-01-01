import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysStack"
    tile: WidgetSizes.tall
    defaultPos: Qt.point(1685, 55)
    readonly property bool low: height / root.k < 280
    readonly property real rowH: Math.max(root.px(28), Math.min(root.px(54), (height - root.px(24) - root.px(96) - 3 * gap) / 3))
    readonly property real gap: root.px(4)
    readonly property var items: [
        { label: "CPU", icon: "memory", value: sys.cpu, detail: sys.temp > 0 ? sys.cpuName + " · " + sys.temp + "°" : sys.cpuName },
        { label: "Memory", icon: "memory_alt", value: sys.mem, detail: sys.gb(sys.memUsed) + " of " + sys.gb(sys.memTotal) + " GB" },
        { label: "GPU", icon: "developer_board", value: sys.gpu, detail: sys.gpuTemp > 0 ? sys.gpuName + " · " + sys.gpuTemp + "°" : sys.gpuName },
        { label: "Disk", icon: "hard_drive", value: sys.disk, detail: Math.round(sys.diskFree) + " GB free" }
    ]
    readonly property int active: sys.gpu > sys.cpu && sys.gpu > sys.mem ? 2 : sys.mem >= sys.cpu ? 1 : 0

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent

        Item {
            id: list
            anchors.fill: parent
            anchors.margins: root.px(12)

            readonly property real bigH: height - (root.items.length - 1) * (root.rowH + root.gap)

            Repeater {
                model: (root.items ?? []).length

                Rectangle {
                    id: row
                    readonly property var entry: (root.items ?? [])[row.index] ?? ({})
                    required property int index

                    readonly property bool on: row.index === root.active
                    readonly property bool first: row.index === 0
                    readonly property bool last: row.index === root.items.length - 1

                    y: row.index * (root.rowH + root.gap) + (row.index > root.active ? list.bigH - root.rowH : 0)
                    width: list.width
                    height: row.on ? list.bigH : root.rowH
                    color: row.on ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: root.px(row.on ? 30 : row.first ? 18 : 8)
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: root.px(row.on ? 30 : row.last ? 18 : 8)
                    bottomRightRadius: bottomLeftRadius

                    Behavior on y { SpatialAnim {} }
                    Behavior on height { SpatialAnim {} }
                    Behavior on color { EffectsColorAnim {} }

                    Item {
                        anchors.fill: parent
                        visible: !row.on

                        MaterialIconSymbol {
                            id: rowIcon
                            x: root.px(14)
                            anchors.verticalCenter: parent.verticalCenter
                            content: row.entry.icon
                            iconSize: root.px(20)
                            fill: 1
                            customColor: Colors.surfaceVariantText
                        }
                        CustomText {
                            anchors.left: rowIcon.right
                            anchors.leftMargin: root.px(10)
                            anchors.verticalCenter: parent.verticalCenter
                            content: row.entry.label
                            size: root.px(14)
                        }
                        CustomText {
                            anchors.right: parent.right
                            anchors.rightMargin: root.px(16)
                            anchors.verticalCenter: parent.verticalCenter
                            content: row.entry.value + "%"
                            size: root.px(15)
                            weight: 600
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: root.px(14)
                        anchors.leftMargin: root.px(18)
                        anchors.rightMargin: root.px(18)
                        visible: row.on
                        clip: true

                        CustomText {
                            content: row.entry.label + " · busiest"
                            size: root.px(13)
                            weight: 600
                            customColor: Colors.primaryText
                        }
                        MaterialIconSymbol {
                            anchors.right: parent.right
                            content: row.entry.icon
                            iconSize: root.px(22)
                            fill: 1
                            customColor: Colors.primaryText
                        }
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom

                            CustomText {
                                content: row.entry.value + "%"
                                family: root.display
                                renderType: Text.QtRendering
                                size: root.px(root.low ? 28 : 44)
                                weight: 400
                                customColor: Colors.primaryText
                            }
                            CustomText {
                                width: parent.width
                                visible: !root.low
                                content: row.entry.detail
                                size: root.px(12)
                                weight: 500
                                customColor: Colors.primaryText
                            }
                        }
                    }
                }
            }
        }
    }
}
