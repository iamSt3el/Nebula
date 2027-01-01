import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysHeat"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(3))
    defaultPos: Qt.point(475, 605)
    readonly property int columns: 16
    property var history: []

    readonly property var sample: [
        [41, 30, 22, 55, 70, 62, 35, 20, 44, 28, 18, 36, 52, 40, 24, 41],
        [22, 18, 12, 30, 48, 66, 40, 22, 16, 12, 20, 34, 26, 18, 14, 22],
        [12, 8, 10, 24, 36, 58, 30, 14, 8, 10, 12, 16, 22, 12, 8, 12],
        [9, 6, 4, 10, 14, 20, 12, 8, 6, 4, 8, 12, 10, 6, 4, 9],
        [18, 12, 20, 16, 8, 14, 22, 26, 18, 12, 16, 20, 24, 16, 12, 18],
        [26, 34, 28, 40, 22, 16, 30, 44, 36, 24, 18, 28, 32, 26, 20, 26],
        [7, 4, 6, 8, 12, 6, 4, 8, 14, 6, 4, 6, 8, 4, 6, 7],
        [11, 8, 12, 14, 10, 6, 12, 16, 10, 8, 14, 18, 12, 8, 10, 11]
    ]
    readonly property var grid: {
        if (root.preview) return root.sample
        const n = sys.cores.length
        const out = []
        for (let r = 0; r < n; r++) {
            const row = []
            for (let c = 0; c < root.columns; c++) {
                const snap = root.history[root.history.length - root.columns + c]
                row.push(snap ? (snap[r] ?? -1) : -1)
            }
            out.push(row)
        }
        return out
    }

    function tone(v) {
        return v < 0 ? Colors.surfaceContainerLow
            : v < 10 ? Colors.surfaceContainerHigh
            : v < 25 ? Colors.primaryContainer
            : v < 45 ? Qt.tint(Colors.primaryContainer, Qt.alpha(Colors.primary, 0.35))
            : v < 70 ? Qt.tint(Colors.primaryContainer, Qt.alpha(Colors.primary, 0.7))
            : Colors.primary
    }

    Timer {
        interval: 8000
        repeat: true
        running: !root.preview
        triggeredOnStart: true
        onTriggered: {
            if (sys.cores.length === 0) return
            const next = root.history.slice(-(root.columns - 1))
            next.push(sys.cores.slice())
            root.history = next
        }
    }

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        CustomText {
            x: root.px(18)
            y: root.px(14)
            content: "Thread heat"
            size: root.px(15)
            weight: 500
        }
        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: root.px(18)
            y: root.px(16)
            visible: !root.compact
            content: "last 2 min"
            size: root.px(12)
            customColor: Colors.surfaceVariantText
        }

        Column {
            id: rows
            x: root.px(18)
            y: root.px(48)
            width: parent.width - root.px(36)
            height: parent.height - root.px(48) - root.px(16)
            spacing: root.px(3)

            readonly property int count: Math.max(1, root.grid.length)
            readonly property real rowH: Math.max(4, (height - spacing * (count - 1)) / count)
            readonly property bool labelled: rowH >= 13
            readonly property real labelW: root.px(labelled ? 17 : 0)
            readonly property real cellW: (width - labelW - 3 * (root.columns - 1)) / root.columns

            Repeater {
                model: (root.grid ?? []).length

                Item {
                    id: line
                    required property int index
                    readonly property var entry: (root.grid ?? [])[line.index] ?? []

                    width: rows.width
                    height: rows.rowH

                    CustomText {
                        visible: rows.labelled
                        anchors.verticalCenter: parent.verticalCenter
                        content: line.index + 1
                        size: root.px(11)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }

                    Repeater {
                        model: line.entry.length

                        Rectangle {
                            required property int index
                            readonly property int entry: line.entry[index] ?? 0

                            x: rows.labelW + index * (rows.cellW + 3)
                            width: rows.cellW
                            height: rows.rowH
                            radius: Math.min(6, height / 2)
                            color: root.tone(entry)

                            Behavior on color { EffectsColorAnim {} }
                        }
                    }
                }
            }
        }
    }
}
