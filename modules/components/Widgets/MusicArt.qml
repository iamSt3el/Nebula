import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.customComponents

ClippingRectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property string source: ""
    property int decode: Math.max(256, Math.ceil(Math.max(root.width, root.height) * 2))

    color: Colors.primaryContainer

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        visible: !art.ready
        x: parent.width * 0.4
        y: parent.height * 0.14
        width: parent.width * 0.48
        height: width
        radius: width / 2
        color: Colors.primary
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        visible: !art.ready
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.28
        color: Colors.primaryContainerText
    }

    SwapImage {
        id: art
        anchors.fill: parent
        source: root.source
        decode: root.decode
        mipmap: true
    }
}
