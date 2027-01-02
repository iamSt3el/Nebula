import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property string label: ""
    property color tone
    property color ink

    signal clicked()

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 48
    radius: area.pressed ? 12 : 24
    color: area.containsMouse ? Qt.tint(root.tone, Qt.alpha(root.ink, 0.1)) : root.tone
    Behavior on radius { SpatialAnim { speed: "fast" } }
    Behavior on color { EffectsColorAnim { speed: "fast" } }

    CustomText {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width - 20)
        content: root.label
        size: 15
        weight: 600
        customColor: root.ink
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
