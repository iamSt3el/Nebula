import QtQuick
import qs.modules.utils

BarWsFace {
    id: worm

    gap: 10 * worm.k
    hug: 12 * worm.k
    cellW: i => (10 + 22 * worm.track.slot(i).act) * worm.k

    Repeater {
        model: worm.track.count
        delegate: BarWsPart {
            id: dot
            required property int index
            readonly property var slot: worm.track.slot(dot.index)
            face: worm
            mid: worm.mid(dot.index)
            len: 10 * worm.k
            thick: 10 * worm.k
            color: Qt.alpha(dot.slot.dotTone, dot.slot.dotTone.a * Math.max(dot.slot.occ, 0))
            border.width: dot.slot.occupied ? 0 : 1.75 * worm.k
            border.color: dot.slot.dotTone
            opacity: (1 - worm.track.near(dot.index)) * worm.track.clamp01(dot.slot.vis)
        }
    }

    BarWsPart {
        readonly property real a: worm.at(Math.min(worm.track.lead, worm.track.tail)) - 16 * worm.k
        readonly property real b: worm.at(Math.max(worm.track.lead, worm.track.tail)) + 16 * worm.k
        face: worm
        mid: (a + b) / 2
        len: b - a
        thick: 12 * worm.k
        color: Colors.primary
        opacity: worm.track.presence
    }
}
