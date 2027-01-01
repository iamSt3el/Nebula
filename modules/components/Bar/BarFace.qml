import QtQuick

Rectangle {
    id: face

    property real grow: 1

    z: -1
    anchors.centerIn: parent
    anchors.alignWhenCentered: face.grow === 1
    width: parent.width * face.grow
    height: face.grow === 1 ? parent.height
        : Math.min(parent.height, face.width * Math.max(1, parent.height / Math.max(1, parent.width)))
    radius: Math.min(parent.width, parent.height) / 2
}
