import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: optionField

    property alias text: fieldInput.text
    property string placeholder: ""
    signal committed(string value)

    implicitWidth: 140
    implicitHeight: 34
    radius: 10
    color: Colors.surfaceContainerHighest
    border.width: fieldInput.activeFocus ? 2 : 0
    border.color: Colors.primary

    TextInput {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: fieldInput
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        color: Colors.inverseSurface
        font.pixelSize: 13
        clip: true
        verticalAlignment: TextInput.AlignVCenter
        onEditingFinished: optionField.committed(text.trim())
    }

    CustomText {
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: fieldInput.text.length === 0 && !fieldInput.activeFocus
        content: optionField.placeholder
        size: 12
        customColor: Colors.outline
    }
}
