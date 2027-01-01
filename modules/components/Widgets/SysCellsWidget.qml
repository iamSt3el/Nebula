import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "sysCells"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 55)
    backdropRadius: Math.min(width, height) / 2
    readonly property real gap: 3
    readonly property real grow: root.portrait ? 2.4 : 1.5

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Grid {
            id: bar
            anchors.fill: parent
            anchors.margins: 16
            columns: root.portrait ? 1 : bar.count
            spacing: root.gap
            readonly property int count: Math.max(1, sys.cores.length)
            readonly property real across: Math.min(width, height)
            readonly property real unit: (Math.max(width, height) - root.gap * (count - 1)) / (count - 1 + root.grow)
            readonly property real inset: bar.unit < 14 ? 2 : 5

            Repeater {
                model: (sys.cores ?? []).length

                Rectangle {
                    id: cell
                    required property int index
                    readonly property int entry: (sys.cores ?? [])[cell.index] ?? 0
                    readonly property bool peakCore: cell.index === sys.topCore
                    readonly property real length: cell.peakCore ? bar.unit * root.grow : bar.unit
                    readonly property real innerR: Math.min(8, bar.unit / 2)
                    readonly property real headR: cell.index === 0 ? bar.across / 2 : cell.innerR
                    readonly property real tailR: cell.index === bar.count - 1 ? bar.across / 2 : cell.innerR
                    readonly property real fillR: Math.max(2, cell.innerR - bar.inset + 1)
                    readonly property bool lead: cell.entry >= 50
                    width: root.portrait ? bar.across : cell.length
                    height: root.portrait ? cell.length : bar.across
                    color: Colors.surfaceContainerHigh
                    topLeftRadius: cell.headR
                    bottomLeftRadius: root.portrait ? cell.tailR : cell.headR
                    topRightRadius: root.portrait ? cell.headR : cell.tailR
                    bottomRightRadius: cell.tailR
                    Behavior on width { enabled: !root.portrait; SpatialAnim {} }
                    Behavior on height { enabled: root.portrait; SpatialAnim {} }

                    Rectangle {
                        x: bar.inset
                        y: parent.height - height - bar.inset
                        width: root.portrait ? Math.max(6, (parent.width - bar.inset * 2) * cell.entry / 100) : parent.width - bar.inset * 2
                        height: root.portrait ? parent.height - bar.inset * 2 : Math.max(6, (parent.height - bar.inset * 2) * cell.entry / 100)
                        color: cell.peakCore ? Colors.primary : Colors.primaryContainer
                        topLeftRadius: root.portrait ? Math.max(cell.fillR, cell.headR - 7) : cell.fillR
                        topRightRadius: cell.fillR
                        bottomLeftRadius: Math.max(cell.fillR, (root.portrait ? cell.tailR : cell.headR) - 7)
                        bottomRightRadius: root.portrait ? cell.fillR : Math.max(cell.fillR, cell.tailR - 7)
                        Behavior on width { enabled: root.portrait; SpatialAnim {} }
                        Behavior on height { enabled: !root.portrait; SpatialAnim {} }
                    }

                    CustomText {
                        x: !root.portrait ? (cell.width - width) / 2 : cell.lead ? 12 : cell.width - width - 12
                        y: root.portrait ? (cell.height - height) / 2 : 8
                        visible: root.portrait ? cell.peakCore && cell.height >= 16
                               : cell.peakCore ? cell.width >= 36 : bar.unit >= 18
                        content: !cell.peakCore ? cell.index + 1 : cell.entry + (root.portrait ? "" : "%")
                        size: root.portrait ? 12 : cell.peakCore ? 13 : 12
                        weight: cell.peakCore ? 700 : 600
                        customColor: cell.peakCore ? ((root.portrait ? cell.lead : cell.entry >= 72) ? Colors.primaryText : Colors.surfaceText)
                            : cell.entry >= 72 ? Colors.primaryContainerText : Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
