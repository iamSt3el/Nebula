import QtQuick
import qs.modules.utils

BarWsFace {
    id: con

    halo: false
    gap: 3 * con.k
    hug: 24 * con.k
    cellW: i => (24 + 21 * con.track.slot(i).act) * con.k

    readonly property var ends: {
        const seen = con.track.slots.filter(s => s && s.shown).map(s => s.index)
        return [seen[0] ?? 0, seen[seen.length - 1] ?? 0]
    }

    Repeater {
        model: con.track.count
        delegate: Item {
            id: cell
            required property int index
            readonly property var slot: con.track.slot(cell.index)
            readonly property real lit: con.track.clamp01(cell.slot.act * 1.25)
            readonly property real inner: (6 + 6 * cell.slot.lit) * con.k
            readonly property color rest: con.track.mix(
                con.track.mix(Qt.alpha(Colors.surfaceContainerHighest, 0.7), Colors.secondaryContainer, cell.slot.occ),
                Colors.outline, 0.25 * cell.slot.hov)
            opacity: con.track.clamp01(cell.slot.vis)

            BarWsPart {
                face: con
                mid: con.mid(cell.index)
                len: con.wide(cell.index)
                thick: 24 * con.k
                startR: Math.min(len / 2, cell.index === con.ends[0] ? 12 * con.k : cell.inner)
                endR: Math.min(len / 2, cell.index === con.ends[1] ? 12 * con.k : cell.inner)
                color: con.track.mix(con.track.mix(cell.rest, Colors.error, cell.slot.alarm), Colors.primary, cell.lit)
            }

            BarWsNum {
                face: con
                mid: con.mid(cell.index)
                size: 12
                text: cell.index + 1
                color: cell.lit > 0.5 ? Colors.primaryText
                     : cell.slot.onOther ? con.track.far
                     : con.track.mix(con.track.mix(con.track.dim, con.track.ink, cell.slot.occ), Colors.errorText, cell.slot.alarm)
            }
        }
    }
}
