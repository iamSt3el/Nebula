import QtQuick
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: roll

    property string content: ""
    property int dir: 1
    property int size: 14
    property int weight: 400
    property string family: ""
    property color ink: "white"
    property string was: ""
    property string now: ""
    property real t: 1

    implicitHeight: fresh.implicitHeight
    clip: true

    onContentChanged: {
        if (roll.now === "" || !roll.visible) {
            roll.now = roll.content
            return
        }
        roll.was = roll.now
        roll.now = roll.content
        move.restart()
    }

    NumberAnimation {
        id: move
        target: roll
        property: "t"
        from: 0
        to: 1
        duration: M3Motion.scaled(420)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
    }

    CustomText {
        id: gone
        width: parent.width
        y: Math.round(-roll.dir * 0.8 * height * roll.t)
        visible: roll.t < 1
        opacity: Math.max(0, 1 - roll.t * 2.2)
        content: roll.was
        size: roll.size
        weight: roll.weight
        elide: Text.ElideRight
        renderType: Text.QtRendering
        customColor: roll.ink
        Component.onCompleted: if (roll.family !== "") gone.family = Qt.binding(() => roll.family)
    }

    CustomText {
        id: fresh
        width: parent.width
        y: Math.round(roll.dir * 0.9 * height * (1 - roll.t))
        opacity: Math.min(1, roll.t * 1.6)
        content: roll.now
        size: roll.size
        weight: roll.weight
        elide: Text.ElideRight
        renderType: Text.QtRendering
        customColor: roll.ink
        Component.onCompleted: if (roll.family !== "") fresh.family = Qt.binding(() => roll.family)
    }
}
