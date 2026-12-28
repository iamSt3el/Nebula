import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root
    color: Qt.alpha(Colors.surface, 0.5)
    radius: 20

    property var network
    property string qrSource: ""
    property bool failed: false
    signal close

    implicitWidth: 280
    implicitHeight: 280

    Component.onCompleted: {
        if (network)
            ServiceNetwork.generateQr(network.name, network.security)
    }

    
    MouseArea{
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.close()
    }

    Connections {
        target: ServiceNetwork
        function onQrGenerated(source) {
            root.failed = false
            root.qrSource = source
        }
        function onQrFailed() {
            root.failed = true
        }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        width: 240
        height: 240
        radius: 20
        color: Colors.surfaceContainerHigh
        anchors.centerIn: parent


        NumberAnimation on scale{
            from: 0.7
            to: 1
            duration: 300
            easing.type: Easing.OutQuad
        }
        ClippingWrapperRectangle{
            anchors.fill: parent
            anchors.margins: 10
            radius: 20
            color: "transparent"
            Image {
                id: qrImage
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                source: root.qrSource
                visible: root.qrSource !== ""
                smooth: false
                cache: false
            }
        }

        Text {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: statusText
            anchors.centerIn: parent
            text: root.failed ? "Couldn't make a code" : "Making a code…"
            color: Colors.surfaceText
            visible: root.qrSource === ""
        }
    }
}
