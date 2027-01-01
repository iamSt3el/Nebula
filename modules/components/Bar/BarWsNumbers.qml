import QtQuick
import qs.modules.utils

BarWsFace {
    id: nums

    Repeater {
        model: nums.track.count
        delegate: BarWsNum {
            id: digit
            required property int index
            readonly property var slot: nums.track.slot(digit.index)
            face: nums
            mid: nums.mid(digit.index)
            off: nums.turned ? 0 : -1 * nums.k
            size: 14
            strong: digit.slot.lit > 0.5
            text: digit.index + 1
            color: nums.track.mix(digit.slot.numTone, Colors.primary, digit.slot.lit)
            opacity: nums.track.clamp01(digit.slot.vis)
        }
    }

    BarWsPart {
        readonly property real a: nums.at(Math.min(nums.track.lead, nums.track.tail)) - 7 * nums.k
        readonly property real b: nums.at(Math.max(nums.track.lead, nums.track.tail)) + 7 * nums.k
        face: nums
        mid: (a + b) / 2
        len: b - a
        thick: 3 * nums.k
        off: 11.5 * nums.k
        color: Colors.primary
        opacity: nums.track.presence
    }
}
