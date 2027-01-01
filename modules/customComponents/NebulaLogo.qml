import QtQuick
import QtQuick.Shapes
import qs.modules.utils
import "LogoMotion.js" as Motion

Item {
    id: root

    property bool tonal: false
    property color color: root.tonal ? Colors.primary : Colors.surfaceText
    property color coreColor: root.tonal ? Colors.tertiary : root.color
    property color lightColor: root.coreColor
    property string motion: "grow"
    property real progress: 1
    property bool hot: false
    property bool working: false
    property bool recolours: true
    readonly property bool playing: clock.running

    property string _next: ""
    property color _arm
    property color _core
    property color _oldArm
    property color _oldCore
    property real _swell: root.hot ? 1 : 0

    readonly property bool _mixing: root.recolours && root.motion === "recolour" && root.progress < 1
    readonly property color _armNow: root.recolours ? root._arm : root.color
    readonly property color _coreNow: root.recolours ? root._core : root.coreColor
    readonly property var _pose: Motion.pose(root.motion, root.progress, root._swell)
    readonly property var _body: Motion.body(root._pose)
    readonly property var _light: Motion.light(root._pose)

    implicitWidth: 48
    implicitHeight: 48

    function play(name) {
        root._next = ""
        clock.stop()
        root.motion = name
        root.progress = 0
        clock.duration = Motion.ms[name]
        clock.start()
    }

    function playAfter(name) {
        if (clock.running && root.motion === "spin")
            root._next = name
        else
            root.play(name)
    }

    function _settle() {
        if (Qt.colorEqual(root._arm, root.color) && Qt.colorEqual(root._core, root.coreColor))
            return
        root._oldArm = root._arm
        root._oldCore = root._core
        root._arm = root.color
        root._core = root.coreColor
        const busy = clock.running && root.motion !== "recolour"
        if (root.recolours && root.visible && Colors.shifting && !busy && (clock.running || root.progress === 1)) {
            root.play("recolour")
        } else if (clock.running && root.motion === "recolour") {
            clock.stop()
            root.progress = 1
        }
    }

    Component.onCompleted: {
        root._arm = root.color
        root._core = root.coreColor
    }

    onColorChanged: Qt.callLater(root._settle)
    onCoreColorChanged: Qt.callLater(root._settle)
    onWorkingChanged: if (root.working && !(clock.running && root.motion === "spin")) root.play("spin")

    Behavior on _swell {
        NumberAnimation {
            duration: 360
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }

    NumberAnimation {
        id: clock
        target: root
        property: "progress"
        from: 0
        to: 1
        onFinished: {
            const next = root._next !== "" ? root._next : root.working && root.motion === "spin" ? "spin" : ""
            if (next !== "")
                root.play(next)
        }
    }

    Item {
        width: 100
        height: 100
        scale: Math.min(root.width, root.height) / 100
        transformOrigin: Item.TopLeft
        x: (root.width - Math.min(root.width, root.height)) / 2
        y: (root.height - Math.min(root.width, root.height)) / 2

        Item {
            anchors.fill: parent
            rotation: root._pose.rot

            Repeater {
                model: 4

                Shape {
                    id: limb
                    required property int index
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: root._mixing ? root._oldArm : root._armNow
                        PathSvg { path: root._body[limb.index] }
                    }
                }
            }

            Repeater {
                model: root._pose.to > 0 ? 4 : 0

                Shape {
                    id: lit
                    required property int index
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: root._mixing ? root._armNow : root.lightColor
                        PathSvg { path: root._light[lit.index] }
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 22 * root._pose.core
                height: width
                radius: width / 2
                visible: width > 0.2
                color: root._mixing ? root._oldCore : root._coreNow
            }

            Rectangle {
                anchors.centerIn: parent
                width: 22 * root._pose.core * root._pose.fresh
                height: width
                radius: width / 2
                visible: root._mixing && width > 0.2
                color: root._coreNow
            }

            Repeater {
                model: root._pose.fly > 0 && root._pose.fly < 1 ? 2 : 0

                Rectangle {
                    id: dot
                    required property int index
                    readonly property var at: Motion.spark(root._pose, dot.index === 0 ? 1 : -1)
                    x: dot.at.x - dot.at.r
                    y: dot.at.y - dot.at.r
                    width: 2 * dot.at.r
                    height: width
                    radius: dot.at.r
                    color: root.lightColor
                    opacity: 1 - root._pose.fly * root._pose.fly
                }
            }
        }

        Shape {
            anchors.fill: parent
            visible: root._pose.tick > 0.01
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root._coreNow
                strokeWidth: 9
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: Motion.tick(root._pose.tick) }
            }
        }
    }
}
