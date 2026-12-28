import QtQuick
import QtQuick.Shapes
import qs.modules.utils

Item {
    id: root

    property real phase: 0
    property real reach: 1
    property real orbit: 100
    property real radius: 60
    property real size: 20
    property real glow: 1
    property real rim: 0
    property color rimColor: Colors.surface
    property color color: "white"

    readonly property real _a: Math.cos(root.phase) * root.reach
    readonly property real _b: Math.sin(root.phase) * 0.27 * root.reach
    readonly property real _x: (0.95534 * root._a + 0.29552 * root._b) * root.orbit
    readonly property real _y: (0.95534 * root._b - 0.29552 * root._a) * root.orbit
    readonly property real _near: Math.sin(root.phase)
    readonly property real shown: root._near >= 0 ? 1
        : Math.max(0, Math.min(1, (Math.hypot(root._x, root._y) - root.radius) / root.size + 0.5))

    width: 0
    height: 0
    transform: [
        Scale { xScale: 1 + 0.3 * root._near; yScale: 1 + 0.3 * root._near },
        Translate { x: root._x; y: root._y }
    ]

    Shape {
        id: haze
        width: root.size * 5
        height: width
        x: -width / 2
        y: -height / 2
        opacity: root.shown * root.glow
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: haze.width / 2
                centerY: haze.width / 2
                centerRadius: haze.width / 2
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: Qt.alpha(root.color, 0.34) }
                GradientStop { position: 0.35; color: Qt.alpha(root.color, 0.16) }
                GradientStop { position: 1; color: Qt.alpha(root.color, 0) }
            }
            PathRectangle { width: haze.width; height: haze.width }
        }
    }

    Rectangle {
        width: root.size + root.rim * 2
        height: width
        radius: width / 2
        x: -width / 2
        y: -width / 2
        color: root.rimColor
        opacity: root.shown
        antialiasing: true
    }

    Rectangle {
        width: root.size
        height: width
        radius: width / 2
        x: -width / 2
        y: -width / 2
        color: root.color
        opacity: root.shown
        antialiasing: true
    }
}
