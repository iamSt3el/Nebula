import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/material-shapes.js" as MaterialShapeFn
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root
    configKey: "analogClock"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(400, 200)
    backdropMask: shapeMask

    property real clockSize: root.width

    readonly property string shapeLock: SettingsConfig.widgets.analogShapeLock ?? ""
    readonly property var faceShape: root.shapeLock !== ""
        ? (ShapeLibrary.get(root.shapeLock) ?? MaterialShapeFn.getCookie12Sided())
        : MaterialShapeFn.getCookie12Sided()

    optionsComponent: Component {
        ColumnLayout {
            spacing: 12

            ShapePicker {
                Layout.fillWidth: true
                selected: root.shapeLock
                autoHint: "The classic 12-sided cookie"
                onPicked: name => SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, { analogShapeLock: name })
            }

            ClockOptions {
                Layout.fillWidth: true
                hasHours: false
                hasDate: false
            }
        }
    }

    MaterialShapes.ShapeCanvas {
        anchors.centerIn: parent
        width: root.clockSize
        height: root.clockSize
        roundedPolygon: root.faceShape
        color: WidgetSizes.cardColor
    }

    // Hour hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(10)
        height: root.clockSize * 0.24
        radius: root.px(5)
        color: "transparent"//Colors.surfaceText
        border.width: 2
        border.color: Colors.primary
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
        height: root.clockSize * 0.32
        radius: root.px(3)
        color: Colors.surfaceText
        transformOrigin: Item.Bottom
        rotation: (parseInt(ServiceClock.minute) + parseInt(ServiceClock.seconds) / 60) / 60 * 360
    }

    // Second hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(2)
        height: root.clockSize * 0.35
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
            roundedPolygon: root.faceShape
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
