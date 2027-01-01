import QtQuick
import qs.modules.utils

BarWsFace {
    id: sl

    halo: false
    pad: -sl.k
    cellW: i => 24 * sl.k

    readonly property real head: sl.at(sl.track.pos)
    readonly property real grip: (22 - 14 * sl.track.travel) * sl.k * sl.track.presence
    readonly property real space: 3 * sl.k * sl.track.presence
    readonly property real inset: 2 * sl.k

    BarWsPart {
        face: sl
        len: Math.max(0, sl.head - sl.grip / 2 - sl.space - sl.inset)
        mid: sl.inset + len / 2
        thick: 18 * sl.k
        startR: Math.min(9 * sl.k, len / 2)
        endR: Math.min(3 * sl.k * sl.track.presence, len / 2)
        color: sl.track.mix(Colors.secondaryContainer, Colors.primary, sl.track.presence)
        opacity: len > 5 * sl.k ? 1 : 0
    }

    BarWsPart {
        readonly property real start: sl.head + sl.grip / 2 + sl.space
        face: sl
        len: Math.max(0, sl.length - sl.inset - start)
        mid: start + len / 2
        thick: 18 * sl.k
        startR: Math.min(3 * sl.k * sl.track.presence, len / 2)
        endR: Math.min(9 * sl.k, len / 2)
        color: Colors.secondaryContainer
        opacity: len > 5 * sl.k ? 1 : 0
    }

    Repeater {
        model: sl.track.count
        delegate: BarWsNum {
            id: digit
            required property int index
            readonly property var slot: sl.track.slot(digit.index)
            readonly property bool filled: digit.mid < sl.head && sl.track.presence > 0.5
            readonly property color rest: digit.filled
                ? sl.track.mix(Qt.alpha(Colors.primaryText, 0.6), Colors.primaryText, Math.max(digit.slot.occ, digit.slot.hov))
                : sl.track.mix(Qt.alpha(Colors.secondaryContainerText, 0.7), Colors.surfaceText, Math.max(digit.slot.occ, digit.slot.hov))
            face: sl
            mid: sl.mid(digit.index)
            size: 11
            strong: digit.slot.occupied
            text: digit.index + 1
            color: sl.track.mix(digit.rest, digit.filled ? Colors.errorContainer : Colors.error, digit.slot.alarm)
            opacity: sl.track.clamp01(digit.slot.vis)
                * (1 - sl.track.presence * (1 - sl.track.clamp01((Math.abs(digit.mid - sl.head) / sl.k - 12) / 6)))
        }
    }

    BarWsPart {
        face: sl
        mid: sl.head
        len: sl.grip
        thick: 26 * sl.k
        startR: Math.min(8 * sl.k, len / 2)
        color: Colors.primary
        opacity: sl.track.presence
    }

    BarWsNum {
        face: sl
        mid: sl.head
        text: sl.track.label
        color: Colors.primaryText
        opacity: sl.track.presence * sl.track.clamp01(1 - sl.track.travel * 1.5)
    }
}
