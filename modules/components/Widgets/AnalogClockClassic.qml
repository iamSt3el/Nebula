import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/material-shapes.js" as MaterialShapeFn

WidgetHost {
    id: root
    configKey: "analogClock"
    sizing: "square"
    defaultPos: Qt.point(400, 200)
    backdropMask: shapeMask

    property real clockSize: root.px(200)

    optionsComponent: Component {
        ClockOptions { hasHours: false; hasDate: false }
    }

    // Clock face
    MaterialShapes.ShapeCanvas {
        id: face
        anchors.centerIn: parent
        width: root.clockSize
        height: root.clockSize
        roundedPolygon: MaterialShapeFn.getCircle()
        color: WidgetSizes.cardColor
    }

    // Hour numbers — 12, 3, 6, 9 near the face edge
    Repeater {
        model: [
            { label: "12", angle: -90 },
            { label: "3",  angle:   0 },
            { label: "6",  angle:  90 },
            { label: "9",  angle: 180 }
        ]

        delegate: CustomText {
            property real rad: modelData.angle * Math.PI / 180
            property real r: root.clockSize / 2 - root.px(36)
            x: root.width  / 2 + r * Math.cos(rad) - implicitWidth  / 2
            y: root.height / 2 + r * Math.sin(rad) - implicitHeight / 2
            content: modelData.label
            size: root.px(60)
            weight: 600
            customColor: Colors.primary
            font.family: SettingsConfig.general.displayFont ?? "Titan One"
        }
    }

    // Hour hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(10)
        height: root.clockSize * 0.27
        radius: root.px(5)
        color: Colors.surfaceText
        transformOrigin: Item.Bottom
        rotation: (parseInt(ServiceClock.hour) % 12 + parseInt(ServiceClock.minute) / 60) / 12 * 360
        Behavior on rotation {
            RotationAnimation { direction: RotationAnimation.Clockwise; duration: 400; easing.type: Easing.OutCubic }
        }
    }

    // Minute hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(6)
        height: root.clockSize * 0.37
        radius: root.px(3)
        color: Colors.surfaceText
        transformOrigin: Item.Bottom
        rotation: (parseInt(ServiceClock.minute) + parseInt(ServiceClock.seconds) / 60) / 60 * 360
    }

    // Second hand — bottom exactly at center
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(2)
        height: root.clockSize * 0.40
        radius: 1
        color: Colors.primary
        transformOrigin: Item.Bottom
        rotation: parseInt(ServiceClock.seconds) / 60 * 360
        Behavior on rotation {
            RotationAnimation { direction: RotationAnimation.Clockwise; duration: 200; easing.type: Easing.Linear }
        }
    }

    // Center cap
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.centerIn: parent
        width: root.px(14); height: root.px(14); radius: root.px(7)
        color: Colors.primary
        z: 10
    }
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.centerIn: parent
        width: root.px(6); height: root.px(6); radius: root.px(3)
        color: Colors.primaryText
        z: 11
    }
    Item {
        id: maskSource
        anchors.fill: parent

        MaterialShapes.ShapeCanvas {
            anchors.centerIn: parent
            width: root.clockSize
            height: root.clockSize
            roundedPolygon: MaterialShapeFn.getCircle()
            color: "white"
        }
    }

    Item {
        width: 0
        height: 0
        clip: true

        ShaderEffectSource {
            id: shapeMask
            width: root.width
            height: root.height
            textureSize: Qt.size(root.width, root.height)
            sourceItem: maskSource
            hideSource: true
            live: true
        }
    }
}
