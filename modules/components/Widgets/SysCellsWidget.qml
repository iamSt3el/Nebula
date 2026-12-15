import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysCells"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 55)
    resizable: true
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(8, 1)
    backdropRadius: height / 2
    readonly property real gap: 3
    readonly property real grow: 1.5

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: height / 2

        Row {
            id: bar
            anchors.fill: parent
            anchors.margins: 16
            spacing: root.gap

            readonly property int count: Math.max(1, sys.cores.length)
            readonly property real unit: (width - root.gap * (count - 1)) / (count - 1 + root.grow)

            Repeater {
                model: (sys.cores ?? []).length

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: cell
                    readonly property int entry: (sys.cores ?? [])[cell.index] ?? 0
                    required property int index

                    readonly property bool peakCore: cell.index === sys.topCore
                    readonly property real endR: bar.height / 2
                    readonly property real leftR: cell.index === 0 ? cell.endR : 8
                    readonly property real rightR: cell.index === bar.count - 1 ? cell.endR : 8

                    width: cell.peakCore ? bar.unit * root.grow : bar.unit
                    height: bar.height
                    color: Colors.surfaceContainerHigh
                    topLeftRadius: cell.leftR
                    bottomLeftRadius: cell.leftR
                    topRightRadius: cell.rightR
                    bottomRightRadius: cell.rightR

                    Behavior on width { SpatialAnim {} }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        x: 5
                        width: parent.width - 10
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        height: Math.max(6, (parent.height - 10) * cell.entry / 100)
                        color: cell.peakCore ? Colors.primary : Colors.primaryContainer
                        topLeftRadius: 4
                        topRightRadius: 4
                        bottomLeftRadius: Math.max(4, cell.leftR - 7)
                        bottomRightRadius: Math.max(4, cell.rightR - 7)

                        Behavior on height { SpatialAnim {} }
                    }

                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 8
                        visible: cell.peakCore ? cell.width >= 36 : bar.unit >= 18
                        content: cell.peakCore ? cell.entry + "%" : cell.index + 1
                        size: cell.peakCore ? 13 : 12
                        weight: cell.peakCore ? 700 : 600
                        customColor: cell.peakCore ? (cell.entry >= 72 ? Colors.primaryText : Colors.surfaceText)
                            : cell.entry >= 72 ? Colors.primaryContainerText : Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
