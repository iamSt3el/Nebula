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
        anchors.centerIn: parent
        width: root.clockSize
        height: root.clockSize
        roundedPolygon: MaterialShapeFn.getCircle()
        color: WidgetSizes.cardColor
    }

    // 12 o'clock dot — absolute y so it's independent of ShapeCanvas geometry
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        x: root.width  / 2 - width  / 2
        y: root.height / 2 - root.clockSize / 2 + root.px(12)
        width: root.px(6); height: root.px(6); radius: root.px(3)
        color: Colors.primary
    }

    // Hour hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(6)
        height: root.clockSize * 0.30
        radius: root.px(3)
        color: Colors.surfaceVariantText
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
        width: root.px(3)
        height: root.clockSize * 0.40
        radius: root.px(1.5)
        color: Colors.surfaceVariantText
        transformOrigin: Item.Bottom
        rotation: (parseInt(ServiceClock.minute) + parseInt(ServiceClock.seconds) / 60) / 60 * 360
    }

    // Second hand
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        width: root.px(2)
        height: root.clockSize * 0.42
        radius: 1
        color: Colors.primary
        transformOrigin: Item.Bottom
        rotation: parseInt(ServiceClock.seconds) / 60 * 360
        Behavior on rotation {
            RotationAnimation { direction: RotationAnimation.Clockwise; duration: 200; easing.type: Easing.Linear }
        }
    }

    // Center dot
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.centerIn: parent
        width: root.px(8); height: root.px(8); radius: root.px(4)
        color: Colors.surfaceVariantText
        z: 10
    }

    // Date badge — absolute position, ~65% radius at 4 o'clock direction
    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: badge
        x: root.width  / 2 + root.clockSize * 0.36 - width  / 2
        y: root.height / 2 + root.clockSize * 0.04 - height / 2
        height: root.px(22)
        width: dateText.implicitWidth + root.px(16)
        radius: root.px(11)
        color: Colors.primary
        z: 5

        CustomText {
            id: dateText
            anchors.centerIn: parent
            content: ServiceClock.date
            size: root.px(12)
            weight: 700
            customColor: Colors.primaryText
        }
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
