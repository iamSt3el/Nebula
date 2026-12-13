pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Row {
    id: root

    property real u: 1
    property var entries: []
    property int limit: 3
    property color plate: Colors.surfaceContainer
    property color ink: Colors.surfaceVariantText
    property color accent: Colors.primary

    spacing: 12 * root.u

    Repeater {
        model: root.entries.slice(0, root.limit)

        delegate: Rectangle {
            id: chip
            required property var modelData
            width: chipRow.implicitWidth + 36 * root.u
            height: 50 * root.u
            radius: height / 2
            color: root.plate

            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: 10 * root.u

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: chip.modelData.icon
                    iconSize: Math.round(26 * root.u)
                    fill: 1
                    customColor: root.accent
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: chip.modelData.value
                    size: Math.round(20 * root.u)
                    weight: 500
                    customColor: root.ink
                }
            }
        }
    }
}
