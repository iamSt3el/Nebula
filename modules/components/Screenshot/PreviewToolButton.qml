import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property string icon: ""
    property color ink: Colors.surfaceText
    property string tip: ""
    signal clicked()

    implicitWidth: 40
    implicitHeight: 40

    MaterialIconSymbol {
        anchors.centerIn: parent
        content: root.icon
        iconSize: ripple.pressed ? 18 : 20
        Behavior on iconSize { SpatialAnim { speed: "fast" } }
        customColor: root.ink
    }

    RippleEffect {
        id: ripple
        anchors.fill: parent
        radius: height / 2
        hoverColor: Qt.alpha(root.ink, 0.10)
        rippleColor: Qt.alpha(root.ink, 0.20)
        onClicked: root.clicked()
    }

    CustomToolTip {
        content: root.tip
        visible: root.tip !== "" && ripple.containsMouse && !ripple.pressed
    }
}
