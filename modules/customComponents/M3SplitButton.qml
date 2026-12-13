import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

RowLayout {
    id: root

    property string label: ""
    property bool open: false
    property bool strong: true

    signal pressed()
    signal toggled()

    readonly property color fill: root.strong ? Colors.primary : Colors.secondaryContainer
    readonly property color ink: root.strong ? Colors.primaryText : Colors.secondaryContainerText

    spacing: 2

    M3Spring {
        id: leadInner
        to: leadRipple.pressed ? 12 : 4
        speed: "effects"
        epsilon: 0.01
    }

    M3Spring {
        id: trailInner
        to: root.open ? 20 : trailRipple.pressed ? 12 : 4
        speed: "fast"
        epsilon: 0.01
    }

    Rectangle {
        Layout.preferredHeight: 40
        Layout.preferredWidth: splitLabel.implicitWidth + 28
        topLeftRadius: 20
        bottomLeftRadius: 20
        topRightRadius: leadInner.value
        bottomRightRadius: leadInner.value
        color: root.fill
        Behavior on color { EffectsColorAnim { speed: "fast" } }

        CustomText {
            id: splitLabel
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 1
            content: root.label
            size: 13
            weight: 700
            customColor: root.ink
        }

        RippleEffect {
            id: leadRipple
            anchors.fill: parent
            topLeftRadius: 20
            bottomLeftRadius: 20
            topRightRadius: leadInner.value
            bottomRightRadius: leadInner.value
            hoverColor: Qt.alpha(root.ink, 0.08)
            rippleColor: Qt.alpha(root.ink, 0.18)
            onClicked: root.pressed()
        }
    }

    Rectangle {
        Layout.preferredHeight: 40
        Layout.preferredWidth: 36
        topLeftRadius: trailInner.value
        bottomLeftRadius: trailInner.value
        topRightRadius: 20
        bottomRightRadius: 20
        color: root.fill
        Behavior on color { EffectsColorAnim { speed: "fast" } }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "keyboard_arrow_down"
            iconSize: 20
            customColor: root.ink
            rotation: root.open ? 180 : 0
            Behavior on rotation { SpatialAnim { speed: "fast" } }
        }

        RippleEffect {
            id: trailRipple
            anchors.fill: parent
            topLeftRadius: trailInner.value
            bottomLeftRadius: trailInner.value
            topRightRadius: 20
            bottomRightRadius: 20
            hoverColor: Qt.alpha(root.ink, 0.08)
            rippleColor: Qt.alpha(root.ink, 0.18)
            onClicked: root.toggled()
        }
    }
}
