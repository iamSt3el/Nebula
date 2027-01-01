import QtQuick
import qs.modules.utils
import qs.modules.settings

BarWsFace {
    id: bounce

    property real hop: bounce.track.index
    Behavior on hop {
        enabled: bounce.track.seen
        NumberAnimation { duration: M3Motion.scaled(420); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.45, 0.05, 0.3, 1, 1, 1] }
    }

    property real rise: 0
    property real lift: 0
    property real sx: 1
    property real sy: 1
    readonly property real ball: 20 * bounce.k

    Connections {
        target: bounce.track
        function onLeaving() {
            bounce.rise = Math.min(6, 2 + 2 * Math.abs(bounce.track.activeIndex - bounce.track.index)) * bounce.k
            jump.restart()
        }
    }

    component Squash: ParallelAnimation {
        id: squash
        property real along: 1
        property real across: 1
        property int ms: 50
        NumberAnimation { target: bounce; property: "sx"; to: squash.along; duration: M3Motion.scaled(squash.ms); easing.type: Easing.OutQuad }
        NumberAnimation { target: bounce; property: "sy"; to: squash.across; duration: M3Motion.scaled(squash.ms); easing.type: Easing.OutQuad }
    }

    ParallelAnimation {
        id: jump
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.scaled(50) }
            NumberAnimation { target: bounce; property: "lift"; to: bounce.rise; duration: M3Motion.scaled(160); easing.type: Easing.OutQuad }
            NumberAnimation { target: bounce; property: "lift"; to: 0; duration: M3Motion.scaled(150); easing.type: Easing.InQuad }
        }
        SequentialAnimation {
            Squash { along: 1.12; across: 0.88; ms: 50 }
            Squash { along: 0.94; across: 1.08; ms: 160 }
            Squash { along: 1; across: 1; ms: 150 }
            Squash { along: 1.14; across: 0.86; ms: 40 }
            Squash { along: 1; across: 1; ms: 120 }
        }
    }

    Repeater {
        model: bounce.track.count
        delegate: BarWsNum {
            id: digit
            required property int index
            readonly property var slot: bounce.track.slot(digit.index)
            face: bounce
            mid: bounce.mid(digit.index)
            strong: digit.slot.occupied
            text: digit.index + 1
            color: digit.slot.numTone
            opacity: bounce.track.clamp01(digit.slot.vis)
        }
    }

    BarWsPart {
        id: marker
        face: bounce
        mid: bounce.at(bounce.hop)
        len: bounce.ball * bounce.sx
        thick: bounce.ball * bounce.sy
        off: -bounce.lift + bounce.ball * (1 - bounce.sy) / 2
        color: Colors.primary
        opacity: bounce.track.presence
    }

    Item {
        x: marker.x
        y: marker.y
        width: marker.width
        height: marker.height
        clip: true
        visible: marker.visible
        opacity: marker.opacity

        Item {
            x: -marker.x
            y: -marker.y

            Repeater {
                model: bounce.track.count
                delegate: BarWsNum {
                    id: inked
                    required property int index
                    face: bounce
                    mid: bounce.mid(inked.index)
                    text: inked.index + 1
                    color: Colors.primaryText
                    opacity: bounce.track.clamp01(bounce.track.slot(inked.index).vis)
                }
            }
        }
    }
}
