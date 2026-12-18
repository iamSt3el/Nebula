import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    id: btn

    property string label: ""
    property string icon: ""
    property bool primary: false
    signal triggered

    Layout.fillWidth: true
    Layout.preferredWidth: btn.primary ? 16 : 10
    implicitHeight: 40
    radius: btn.primary ? 20 : 14
    color: btn.primary
        ? (hover.containsMouse ? Qt.lighter(Colors.primary, 1.08) : Colors.primary)
        : hover.containsMouse ? Qt.lighter(Colors.surfaceContainerHighest, 1.18) : Colors.surfaceContainerHighest
    Behavior on color { EffectsColorAnim {} }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, btn.width - 12)
        spacing: 5

        MaterialIconSymbol {
            visible: btn.icon !== ""
            content: btn.icon
            iconSize: 16
            customColor: text.customColor
        }

        CustomText {
            id: text
            Layout.fillWidth: true
            content: btn.label
            size: 12
            weight: 600
            elide: Text.ElideRight
            maximumLineCount: 1
            customColor: btn.primary ? Colors.primaryText : Colors.surfaceText
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.triggered()
    }
}
