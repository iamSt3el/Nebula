import QtQuick
import QtQuick.Shapes
import qs.modules.customComponents
import "stretchPaths.js" as StretchPaths

Item {
    id: root

    property string hour: "12"
    property int minute: 0
    property color ink: "white"
    property color accent: "white"
    property bool animated: true

    readonly property string minuteText: String(root.minute).padStart(2, "0")
    readonly property bool stacked: root.height > root.width * 0.8
    readonly property real drift: 0.35 * root.minute / 60
    readonly property real size: root.stacked
        ? Math.max(1, Math.min((root.height - 8) / 1.62, root.width / 1.3))
        : Math.max(1, Math.min((root.height - 8) / 0.762, root.width / 2.25))
    readonly property real gap: root.size * 0.026
    readonly property real room: Math.max(1, root.width - 8 - root.gap)
    readonly property real share: 0.3 + 0.4 * root.minute / 60
    readonly property real hourRoom: root.stacked ? (root.width - 8) * (1 - root.drift) : Math.max(root.size * StretchPaths.lengthAt(root.hour, 25),
                                              Math.min(root.room - root.size * StretchPaths.lengthAt(root.minuteText, 25),
                                                       root.room * (1 - root.share)))

    readonly property real hourWide: Math.max(25, Math.min(151, root.animated ? hourSpring.value : hourSpring.to))
    readonly property real minuteRoom: root.stacked ? (root.width - 8) * (0.65 + root.drift) : root.room - root.hourRoom
    readonly property real minuteWide: Math.max(25, Math.min(151, root.animated ? minuteSpring.value : minuteSpring.to))
    readonly property real hourLength: root.size * StretchPaths.lengthAt(root.hour, root.hourWide)
    readonly property real minuteLength: root.size * StretchPaths.lengthAt(root.minuteText, root.minuteWide)
    readonly property real startX: root.stacked ? (root.width - root.hourLength) / 2
                                                : (root.width - root.hourLength - root.gap - root.minuteLength) / 2
    readonly property real minuteX: root.stacked ? (root.width - root.minuteLength) / 2 : root.startX + root.hourLength + root.gap
    readonly property real base: root.stacked ? root.height / 2 - root.size * 0.05 : (root.height + root.size * 0.716) / 2
    readonly property real minuteBase: root.stacked ? root.height / 2 + root.size * 0.766 : root.base

    M3Spring {
        id: hourSpring
        to: StretchPaths.widthFor(root.hour, root.hourRoom / root.size)
        speed: "slow"
        damping: 0.6
        epsilon: 0.02
    }

    M3Spring {
        id: minuteSpring
        to: StretchPaths.widthFor(root.minuteText, root.minuteRoom / root.size)
        speed: "slow"
        damping: 0.6
        epsilon: 0.02
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: root.ink
            fillRule: ShapePath.WindingFill
            PathSvg { path: StretchPaths.outline(root.hour, root.hourWide, root.startX, root.base, root.size, true) }
        }

        ShapePath {
            strokeWidth: -1
            fillColor: root.ink
            fillRule: ShapePath.WindingFill
            PathSvg { path: StretchPaths.outline(root.hour, root.hourWide, root.startX, root.base, root.size) }
        }

        ShapePath {
            strokeWidth: -1
            fillColor: root.accent
            fillRule: ShapePath.WindingFill
            PathSvg { path: StretchPaths.outline(root.minuteText, root.minuteWide, root.minuteX, root.minuteBase, root.size, true) }
        }

        ShapePath {
            strokeWidth: -1
            fillColor: root.accent
            fillRule: ShapePath.WindingFill
            PathSvg { path: StretchPaths.outline(root.minuteText, root.minuteWide, root.minuteX, root.minuteBase, root.size) }
        }
    }
}
