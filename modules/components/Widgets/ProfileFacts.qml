import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

GridLayout {
    id: root

    property var facts: []
    property int valueSize: 17
    property int tileHeight: 50
    property real k: 1
    property bool list: false
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    function px(n) { return Math.round(n * root.k) }

    columns: root.list ? 1 : Math.max(1, root.facts.length)
    columnSpacing: root.px(3)
    rowSpacing: root.px(3)

    Repeater {
        model: root.facts

        delegate: Rectangle {
            id: tile
            required property var modelData
            required property int index
            readonly property real big: root.px(18)
            readonly property real small: root.px(6)
            readonly property bool first: tile.index === 0
            readonly property bool last: tile.index === root.facts.length - 1

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            implicitHeight: root.px(root.list ? 34 : root.tileHeight)
            topLeftRadius: tile.first ? tile.big : tile.small
            bottomLeftRadius: (root.list ? tile.last : tile.first) ? tile.big : tile.small
            topRightRadius: (root.list ? tile.first : tile.last) ? tile.big : tile.small
            bottomRightRadius: tile.last ? tile.big : tile.small
            color: Colors.surfaceContainerHigh
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

            readonly property real blockY: (tile.height - value.height - label.height - 1) / 2

            TextMetrics {
                id: labelSize
                font: label.font
                text: label.text
            }

            CustomText {
                id: value
                x: root.list ? label.x + label.width + root.px(6) : root.px(10)
                y: root.list ? (tile.height - height) / 2 : tile.blockY
                width: root.list ? Math.max(0, tile.width - x - root.px(12)) : tile.width - root.px(14)
                horizontalAlignment: root.list ? Text.AlignRight : Text.AlignLeft
                content: tile.modelData.v
                size: root.px(root.list ? Math.min(15, root.valueSize) : root.valueSize)
                weight: 400
                family: root.display
                renderType: Text.QtRendering
                elide: Text.ElideRight
            }
            CustomText {
                id: label
                x: root.px(root.list ? 12 : 10)
                y: root.list ? (tile.height - height) / 2 : tile.blockY + value.height + 1
                width: root.list ? Math.ceil(labelSize.advanceWidth) + 2 : tile.width - root.px(14)
                content: tile.modelData.k
                size: root.px(11)
                weight: 600
                customColor: Colors.surfaceVariantText
                elide: Text.ElideRight
            }
        }
    }
}
