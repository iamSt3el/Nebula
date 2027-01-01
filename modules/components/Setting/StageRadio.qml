import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: radio

    property bool on: false
    signal picked()

    implicitWidth: 32
    implicitHeight: 32

    RippleEffect {
        anchors.centerIn: parent
        width: 40
        height: 40
        radius: 20
        onClicked: if (!radio.on) radio.picked()
    }

    Rectangle {
        anchors.centerIn: parent
        width: 22
        height: 22
        radius: 11
        color: "transparent"
        border.width: 2
        border.color: radio.on ? Colors.primary : Colors.outline
        Behavior on border.color { EffectsColorAnim { speed: "fast" } }
    }

    Rectangle {
        anchors.centerIn: parent
        width: radio.on ? 22 : 0
        height: width
        radius: width / 2
        color: Colors.primary
        opacity: radio.on ? 1 : 0
        Behavior on width { SpatialAnim { speed: "fast" } }
        Behavior on opacity { EffectsAnim { speed: "fast" } }
    }

    MaterialIconSymbol {
        anchors.centerIn: parent
        content: "check"
        iconSize: 15
        customColor: Colors.primaryText
        opacity: radio.on ? 1 : 0
        Behavior on opacity { EffectsAnim { speed: "fast" } }
    }
}
