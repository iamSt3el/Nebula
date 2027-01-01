pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property int hour: 12
    property int minute: 0
    property int second: 0
    property string hourLabel: String(root.hour % 12 === 0 ? 12 : root.hour % 12)
    property string minuteLabel: (root.minute < 10 ? "0" : "") + root.minute
    property bool showSecond: true
    property bool animated: true

    property color hourColor: Colors.primary
    property color hourInk: Colors.primaryText
    property color minuteColor: Colors.tertiary
    property color minuteInk: Colors.tertiaryText
    property color tickColor: Qt.alpha(Colors.primary, 0.4)
    property color secondColor: Colors.tertiary

    readonly property real side: Math.min(root.width, root.height)
    readonly property real hourLength: root.side * 0.154
    readonly property real minuteLength: root.side * 0.357
    readonly property real rim: root.side * 0.484

    property real hourAngle: 0
    property real minuteAngle: 0
    property real secondAngle: 0
    property string shownHour: root.hourLabel
    property string shownMinute: root.minuteLabel
    property bool _ready: false

    readonly property real nudge: {
        const d = Math.abs(((root.minuteAngle - root.hourAngle) % 360 + 540) % 360 - 180)
        const near = Math.max(0, 1 - d / 24)
        return root.side * 0.016 * near * Math.abs(Math.sin(root.minuteAngle * Math.PI / 180))
    }

    Behavior on hourColor { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    Behavior on minuteColor { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    function reach(angle, length) {
        const a = angle * Math.PI / 180
        return Qt.vector2d(Math.sin(a) * length, -Math.cos(a) * length)
    }

    function ahead(from, target) {
        const d = ((target - from) % 360 + 360) % 360
        return from + (d > 270 ? d - 360 : d)
    }

    function turn(anim, from, target) {
        anim.stop()
        anim.to = root.ahead(from, target)
        anim.start()
    }

    Component.onCompleted: {
        const lead = root.animated ? 48 : 0
        root.hourAngle = root.hour % 12 * 30 - lead / 2
        root.minuteAngle = root.minute * 6 - lead
        root.secondAngle = root.second * 6
        root._ready = true
        if (root.animated) {
            root.turn(hourTurn, root.hourAngle, root.hour % 12 * 30)
            root.turn(minuteTurn, root.minuteAngle, root.minute * 6)
        }
    }

    onHourChanged: {
        if (!root._ready)
            return
        if (root.animated)
            root.turn(hourTurn, root.hourAngle, root.hour % 12 * 30)
        else
            root.hourAngle = root.hour % 12 * 30
    }

    onMinuteChanged: {
        if (!root._ready)
            return
        if (root.animated)
            root.turn(minuteTurn, root.minuteAngle, root.minute * 6)
        else
            root.minuteAngle = root.minute * 6
    }

    onSecondChanged: {
        if (!root._ready)
            return
        if (root.animated && root.showSecond)
            root.turn(secondTurn, root.secondAngle, root.second * 6)
        else
            root.secondAngle = root.second * 6
    }

    onHourLabelChanged: {
        if (root._ready && root.animated)
            hourSwap.restart()
        else
            root.shownHour = root.hourLabel
    }

    onMinuteLabelChanged: {
        if (root._ready && root.animated)
            minuteSwap.restart()
        else
            root.shownMinute = root.minuteLabel
    }

    SpatialAnim { id: hourTurn; target: root; property: "hourAngle"; speed: "slow" }
    SpatialAnim { id: minuteTurn; target: root; property: "minuteAngle"; speed: "slow" }
    SpatialAnim { id: secondTurn; target: root; property: "secondAngle"; speed: "fast" }

    SequentialAnimation {
        id: hourSwap
        NumberAnimation { target: hourText; property: "opacity"; to: 0; duration: M3Motion.swap.outDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.outCurve }
        ScriptAction { script: root.shownHour = root.hourLabel }
        NumberAnimation { target: hourText; property: "opacity"; to: 1; duration: M3Motion.swap.fadeDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.inCurve }
    }

    SequentialAnimation {
        id: minuteSwap
        NumberAnimation { target: minuteText; property: "opacity"; to: 0; duration: M3Motion.swap.outDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.outCurve }
        ScriptAction { script: root.shownMinute = root.minuteLabel }
        NumberAnimation { target: minuteText; property: "opacity"; to: 1; duration: M3Motion.swap.fadeDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.inCurve }
    }

    Item {
        id: face
        anchors.centerIn: parent
        width: root.side
        height: root.side

        Repeater {
            model: 4

            delegate: Rectangle {
                id: tick
                required property int index
                readonly property vector2d at: root.reach(tick.index * 90, root.rim)

                width: root.side * 0.028
                height: width
                radius: width / 2
                x: face.width / 2 + tick.at.x - width / 2
                y: face.height / 2 + tick.at.y - height / 2
                color: root.tickColor
            }
        }

        Rectangle {
            readonly property vector2d at: root.reach(root.secondAngle, root.rim)

            visible: root.showSecond
            width: root.side * 0.039
            height: width
            radius: width / 2
            x: face.width / 2 + at.x - width / 2
            y: face.height / 2 + at.y - height / 2
            color: root.secondColor
        }

        ShaderEffect {
            anchors.fill: parent

            readonly property real side: root.side
            readonly property vector2d hourEnd: root.reach(root.hourAngle, root.hourLength)
            readonly property vector2d minuteEnd: root.reach(root.minuteAngle, root.minuteLength)
            readonly property real hourRadius: root.side * 0.125
            readonly property real minuteRadius: root.side * 0.102
            readonly property real gap: root.side * 0.014
            readonly property color hourColor: root.hourColor
            readonly property color minuteColor: root.minuteColor

            fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/capsules.frag.qsb"))
        }

        CapsuleNumber {
            id: minuteText
            readonly property vector2d at: root.reach(root.minuteAngle, root.minuteLength + root.nudge)

            text: root.shownMinute
            capHeight: root.side * 0.105
            maxWidth: root.side * 0.152
            color: root.minuteInk
            centerX: face.width / 2 + at.x
            centerY: face.height / 2 + at.y
        }

        CapsuleNumber {
            id: hourText
            readonly property vector2d at: root.reach(root.hourAngle, root.hourLength)

            text: root.shownHour
            capHeight: root.side * 0.13
            maxWidth: root.side * 0.186
            color: root.hourInk
            centerX: face.width / 2 + at.x
            centerY: face.height / 2 + at.y
        }
    }
}
