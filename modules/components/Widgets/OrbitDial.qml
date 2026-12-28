pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.modules.settings
import qs.modules.customComponents
import "orbitPaths.js" as OrbitPaths

Item {
    id: root

    property string hour: "12"
    property int minute: 0
    property color ink: "white"
    property color badge: "white"
    property color badgeText: "black"
    property bool animated: true

    readonly property real side: Math.min(root.width, root.height)
    readonly property real k: root.side / 360
    readonly property size unit: Qt.size(root.k, root.k)
    readonly property real badgeX: root.side / 2 + 122 * root.k * Math.sin(root.angle * Math.PI / 180)
    readonly property real badgeY: root.side / 2 - 122 * root.k * Math.cos(root.angle * Math.PI / 180)

    property real angle: 0
    property string shownHour: root.hour
    property int shownMinute: root.minute
    property bool _ready: false
    property bool _placed: false
    readonly property bool _inWindow: root.Window.window !== null
    on_InWindowChanged: if (root._inWindow) root._placed = true

    function turnTo(target) {
        const d = ((target - root.angle) % 360 + 540) % 360 - 180
        glide.stop()
        glide.to = root.angle + d
        glide.start()
    }

    Component.onCompleted: {
        if (root._inWindow)
            root._placed = true
        root.shownHour = root.hour
        root.shownMinute = root.minute
        root.angle = root.minute * 6 - (root.animated ? 48 : 0)
        root._ready = true
        if (root.animated)
            root.turnTo(root.minute * 6)
    }

    onHourChanged: {
        if (!root._ready)
            return
        if (root.animated)
            hourSwap.restart()
        else
            root.shownHour = root.hour
    }

    onMinuteChanged: {
        if (!root._ready)
            return
        if (root.animated) {
            root.turnTo(root.minute * 6)
            minuteSwap.restart()
        } else {
            root.angle = root.minute * 6
            root.shownMinute = root.minute
        }
    }

    SpatialAnim {
        id: glide
        target: root
        property: "angle"
        speed: "slow"
    }

    SequentialAnimation {
        id: hourSwap
        NumberAnimation { target: hourFace; property: "p"; to: 0; duration: M3Motion.swap.outDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.outCurve }
        ScriptAction { script: root.shownHour = root.hour }
        SpatialAnim { target: hourFace; property: "p"; to: 1; speed: "slow" }
    }

    SequentialAnimation {
        id: minuteSwap
        NumberAnimation { target: minuteFace; property: "opacity"; to: 0; duration: M3Motion.swap.outDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.outCurve }
        ScriptAction { script: root.shownMinute = root.minute }
        NumberAnimation { target: minuteFace; property: "opacity"; to: 1; duration: M3Motion.swap.fadeDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.inCurve }
    }

    Item {
        anchors.centerIn: parent
        width: root.side
        height: root.side

        Item {
            id: gap
            anchors.fill: parent
            visible: false
            layer.enabled: root._placed

            Shape {
                x: root.badgeX
                y: root.badgeY
                rotation: -root.angle * 6
                transformOrigin: Item.TopLeft
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: "white"
                    scale: root.unit
                    PathSvg { path: OrbitPaths.rim }
                }
            }
        }

        Item {
            anchors.fill: parent
            layer.enabled: root._placed
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskInverted: true
                maskSource: gap
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Shape {
                id: hourFace
                property real p: 1
                anchors.fill: parent
                opacity: Math.max(0, Math.min(1, hourFace.p))
                scale: 0.86 + 0.14 * hourFace.p
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.ink
                    fillRule: ShapePath.WindingFill
                    scale: root.unit
                    PathSvg { path: OrbitPaths.hourPath(root.shownHour) }
                }
            }
        }

        Item {
            x: root.badgeX
            y: root.badgeY

            Shape {
                rotation: -root.angle * 6
                transformOrigin: Item.TopLeft
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.badge
                    scale: root.unit
                    PathSvg { path: OrbitPaths.badge }
                }
            }

            Item {
                id: minuteFace
                readonly property var glyphs: OrbitPaths.minuteGlyphs(root.shownMinute)

                Repeater {
                    model: 2

                    delegate: Shape {
                        id: digit
                        required property int index
                        x: minuteFace.glyphs[digit.index].x * root.k
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeWidth: -1
                            fillColor: root.badgeText
                            fillRule: ShapePath.WindingFill
                            scale: root.unit
                            PathSvg { path: minuteFace.glyphs[digit.index].d }
                        }
                    }
                }
            }
        }
    }
}
