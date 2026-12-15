import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property string label: ""
    property bool filled: false
    property bool clickable: false
    property color tint: Colors.surfaceVariantText

    signal clicked

    implicitWidth: txt.implicitWidth + 20
    implicitHeight: 26
    width: implicitWidth
    height: implicitHeight
    radius: root.filled ? 8 : 13
    color: root.filled ? Colors.secondaryContainer : (root.clickable ? Colors.surfaceContainerHigh : "transparent")
    border.width: root.filled || root.clickable ? 0 : 1
    border.color: Qt.alpha(root.tint, 0.55)

    CustomText {
        id: txt
        anchors.centerIn: parent
        content: root.label
        size: 12
        weight: root.filled ? 600 : 500
        customColor: root.filled ? Colors.secondaryContainerText : (root.clickable ? Colors.surfaceText : root.tint)
    }

    RippleEffect {
        visible: root.clickable
        enabled: root.clickable
        anchors.fill: parent
        radius: root.radius
        onClicked: root.clicked()
    }
}
