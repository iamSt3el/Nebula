import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

Row {
    id: dots
    property string current: "none"
    property var choices: []
    signal picked(string value)
    spacing: 9

    Repeater {
        model: dots.choices

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: tdot
            required property var modelData
            readonly property bool on: dots.current === tdot.modelData.value
            width: 24
            height: 24
            radius: 12
            color: tdot.modelData.value === "none" ? Colors.surfaceContainerHighest : BarLayout.roleColor(tdot.modelData.value)

            MaterialIconSymbol {
                anchors.centerIn: parent
                visible: tdot.modelData.value === "none"
                content: "format_color_reset"
                iconSize: 15
                customColor: Colors.surfaceVariantText
            }

            Rectangle {
                anchors.centerIn: parent
                width: 32
                height: 32
                radius: 16
                color: "transparent"
                border.width: 2
                border.color: Colors.primary
                visible: tdot.on
            }

            MouseArea {
                id: tdotArea
                anchors.fill: parent
                anchors.margins: -3
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dots.picked(tdot.modelData.value)
            }

            CustomToolTip { content: tdot.modelData.label; visible: tdotArea.containsMouse }
        }
    }
}
