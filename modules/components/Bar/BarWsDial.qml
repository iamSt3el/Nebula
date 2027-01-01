import QtQuick
import qs.modules.utils

BarWsFace {
    id: dial

    cells: false
    hug: 30 * dial.k
    readonly property real c: 15 * dial.k
    readonly property int activeId: dial.owner ? dial.owner.activeWsId : -1
    length: dial.turned ? 50 * dial.k : 49 * dial.k + label.implicitWidth

    function ang(i) {
        return 135 + 270 * i / Math.max(1, dial.track.count - 1)
    }

    Repeater {
        model: dial.track.count
        delegate: Item {
            id: tick
            required property int index
            readonly property var slot: dial.track.slot(tick.index)
            x: dial.c
            y: dial.c
            rotation: dial.ang(tick.index)

            Rectangle {
                x: 10.3 * dial.k
                y: -height / 2
                width: 4.7 * dial.k
                height: 2.5 * dial.k
                radius: height / 2
                color: dial.track.mix(tick.slot.dotTone, Colors.primary, tick.slot.lit)
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            }
        }
    }

    Rectangle {
        x: dial.c - width / 2
        y: dial.c - height / 2
        width: 17 * dial.k
        height: 17 * dial.k
        radius: width / 2
        color: area.containsMouse ? dial.track.mix(Colors.surfaceContainerHighest, Colors.outline, 0.25) : Colors.surfaceContainerHighest
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    }

    Item {
        x: dial.c
        y: dial.c
        rotation: dial.ang(dial.track.pos)
        opacity: dial.track.presence

        Rectangle {
            x: -0.5 * dial.k
            y: -height / 2
            width: 8.5 * dial.k
            height: 3 * dial.k
            radius: height / 2
            color: Colors.primary
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        }
    }

    BarWsNum {
        id: label
        face: dial
        mid: dial.turned ? 40 * dial.k : 37 * dial.k + implicitWidth / 2
        size: 17
        text: dial.activeId > 0 ? dial.activeId : "–"
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dial.track.step(1)
    }
}
