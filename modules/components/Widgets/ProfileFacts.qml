import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

RowLayout {
    id: root

    property var facts: []
    property int valueSize: 17
    property int tileHeight: 50
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    spacing: 3

    Repeater {
        model: root.facts

        delegate: Rectangle {
            id: tile

            required property var modelData
            required property int index
            readonly property real startR: tile.index === 0 ? 18 : 6
            readonly property real endR: tile.index === root.facts.length - 1 ? 18 : 6

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            implicitHeight: root.tileHeight
            topLeftRadius: tile.startR
            bottomLeftRadius: tile.startR
            topRightRadius: tile.endR
            bottomRightRadius: tile.endR
            color: Colors.surfaceContainerHigh

            Column {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 4
                spacing: 1

                CustomText {
                    width: parent.width
                    content: tile.modelData.v
                    size: root.valueSize
                    weight: 400
                    family: root.display
                    renderType: Text.QtRendering
                    elide: Text.ElideRight
                }

                CustomText {
                    width: parent.width
                    content: tile.modelData.k
                    size: 11
                    weight: 600
                    customColor: Colors.surfaceVariantText
                    elide: Text.ElideRight
                }
            }
        }
    }
}
