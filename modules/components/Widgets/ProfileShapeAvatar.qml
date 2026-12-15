import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

Item {
    id: root

    property string shape: "cookie9"
    property string source: ServiceProfile.avatar
    property string fallbackIcon: "person"

    Item {
        id: shapeMask
        anchors.fill: parent
        layer.enabled: true
        visible: false

        MaterialShapes.ShapeCanvas {
            anchors.fill: parent
            roundedPolygon: ShapeLibrary.get(root.shape)
            color: "white"
        }
    }

    Item {
        id: face
        anchors.fill: parent
        visible: false

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            color: Colors.primaryContainer
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            visible: pic.status !== Image.Ready
            content: root.fallbackIcon
            iconSize: Math.round(root.width * 0.46)
            fill: 1
            customColor: Colors.primaryContainerText
        }

        Image {
            id: pic
            anchors.fill: parent
            source: root.source
            sourceSize.width: 256
            sourceSize.height: 256
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    MultiEffect {
        anchors.fill: face
        source: face
        maskEnabled: true
        maskSource: shapeMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
