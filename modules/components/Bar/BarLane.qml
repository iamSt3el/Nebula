import QtQuick
import qs.modules.utils

QtObject {
    id: lane

    property Repeater rep: null
    property var fixed: []
    property Item tail: null
    property real gap: 0
    property bool lingering: false
    property bool open: false
    property bool ready: false
    property int rev: 0

    readonly property var list: {
        lane.rev
        const out = []
        const n = lane.rep ? lane.rep.count : 0
        for (let i = 0; i < n; i++)
            out.push(lane.rep.itemAt(i))
        for (const c of lane.fixed)
            out.push(c)
        if (lane.tail)
            out.push(lane.tail)
        return out
    }
    readonly property var lay: {
        const xs = []
        let x = 0
        let before = 0
        for (const c of lane.list) {
            const pc = c ? Math.min(1, c.pc) : 0
            x += lane.gap * Math.min(pc, before)
            xs.push(x)
            x += c ? c.span : 0
            before = Math.max(before, pc)
        }
        return { xs: xs, total: x }
    }
    readonly property bool moving: lane.list.some(c => !!c && (c.dot.moving || c.innerMoving === true))
    readonly property int standing: lane.list.filter(c => !!c && c.pc > 0.001).length

    onLingeringChanged: if (!lane.lingering) lane.clearOut()
    onOpenChanged: if (lane.open) lane.release()

    function live() {
        return lane.ready && lane.lingering && BarLayout.settled
            && lane.list.some(c => !!c && c.pc > 0.001)
    }

    function follow(cell) {
        if (!cell.wanted && lane.lingering && !lane.open && !lane.list.some(c => !!c && c !== cell && c.wanted))
            return
        cell.dot.go(cell.wanted, lane.live())
        if (cell.wanted)
            lane.release()
    }

    function release() {
        for (const c of lane.list) {
            if (c && !c.wanted && c.dot.on)
                c.dot.go(false, lane.live())
        }
    }

    function clearOut() {
        for (const c of lane.list) {
            if (c && !c.wanted && c.dot.on)
                c.dot.snap(false)
        }
    }
}
