import QtQuick
import Qt5Compat.GraphicalEffects

Flickable {
    id: root

    property real fadeSize: 72
    property bool fadeEdges: true
    property real wheelStep: 110

    readonly property real maxY: Math.max(0, root.contentHeight - root.height)
    readonly property bool scrollable: root.maxY > 1
    property real topFade: root.scrollable && root.contentY > 1 ? 1 : 0
    property real bottomFade: root.scrollable && root.contentY < root.maxY - 1 ? 1 : 0
    readonly property real fadeStop: Math.min(0.25, root.fadeSize / Math.max(1, root.height))
    Behavior on topFade { EffectsAnim { speed: "slow" } }
    Behavior on bottomFade { EffectsAnim { speed: "slow" } }

    function wheel(event) {
        smoothGlide.wheel(event)
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    maximumFlickVelocity: 3000
    onMovementStarted: smoothGlide.stop()

    layer.enabled: root.fadeEdges && root.scrollable && root.visible
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: root.width
            height: root.height
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 1 - root.topFade) }
                GradientStop { position: root.fadeStop; color: "black" }
                GradientStop { position: 1 - root.fadeStop; color: "black" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 1 - root.bottomFade) }
            }
        }
    }

    WheelGlide {
        id: smoothGlide
        flick: root
        maxY: root.maxY
        step: root.wheelStep
    }

    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.wheel(event)
    }
}
