import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: tile

    property string action: ""
    property string icon: ""
    property string label: ""
    property string detail: ""
    property string key: ""
    property color tone
    property color ink

    signal picked(string action)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 96
    radius: tileMa.pressed ? 18 : 28
    color: tileMa.containsMouse ? Qt.tint(tile.tone, Qt.alpha(tile.ink, 0.08)) : tile.tone
    Behavior on radius { SpatialAnim { speed: "fast" } }
    Behavior on color { EffectsColorAnim { speed: "fast" } }

    MaterialIconSymbol {
        x: 16
        y: 14
        content: tile.icon
        iconSize: 28
        fill: 1
        customColor: tile.ink
    }

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        width: 22
        height: 22
        radius: 7
        color: Qt.alpha(tile.ink, 0.14)

        CustomText {
            anchors.centerIn: parent
            content: tile.key
            size: 11
            weight: 700
            customColor: tile.ink
        }
    }

    Column {
        x: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        width: tile.width - 32
        spacing: 1

        CustomText {
            content: tile.label
            size: 16
            weight: 600
            customColor: tile.ink
        }
        CustomText {
            width: parent.width
            content: tile.detail
            size: 12
            weight: 400
            elide: Text.ElideRight
            customColor: tile.ink
        }
    }

    MouseArea {
        id: tileMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.picked(tile.action)
    }
}
