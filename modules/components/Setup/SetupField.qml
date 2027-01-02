import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property alias text: input.text
    property bool wanted: false
    property bool editable: true
    property bool wrong: false
    property bool secret: true
    property string icon: "lock"
    property string hint: "Your password"

    signal edited
    signal accepted

    function take() {
        input.forceActiveFocus()
    }

    radius: height / 2
    color: Colors.surfaceContainerHighest
    border.width: root.wrong || input.activeFocus ? 2 : 0
    border.color: root.wrong ? Colors.error : Colors.primary

    onWantedChanged: if (root.wanted) Qt.callLater(root.take)
    onVisibleChanged: if (root.visible && root.wanted) Qt.callLater(root.take)
    Component.onCompleted: if (root.wanted) Qt.callLater(root.take)

    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    MaterialIconSymbol {
        id: sign

        anchors {
            left: parent.left
            leftMargin: 20
            verticalCenter: parent.verticalCenter
        }
        content: root.icon
        iconSize: 22
        customColor: Colors.surfaceVariantText
    }

    TextInput {
        id: input

        anchors {
            left: sign.right
            leftMargin: 12
            right: parent.right
            rightMargin: 20
            top: parent.top
            bottom: parent.bottom
        }
        verticalAlignment: TextInput.AlignVCenter
        echoMode: root.secret ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        font.family: "Rubik"
        font.pixelSize: 16
        color: Colors.surfaceText
        selectionColor: Colors.primary
        selectedTextColor: Colors.primaryText
        enabled: root.editable
        clip: true
        onTextEdited: root.edited()
        onAccepted: root.accepted()

        CustomText {
            anchors.fill: parent
            visible: input.text === ""
            content: root.hint
            size: 16
            weight: 400
            customColor: Colors.surfaceVariantText
        }
    }
}
