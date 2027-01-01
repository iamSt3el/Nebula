import QtQuick
import qs.modules.utils

Item {
    id: face

    property Item owner: null
    property Item track: null
    readonly property real k: face.owner ? face.owner.k : 1
    readonly property bool turned: !!face.owner && face.owner.vertical
    property real cross: 30 * face.k

    property var cellW: i => 22 * face.k
    property real gap: 0
    property real pad: 0
    property real hug: 22 * face.k
    property real tailRoom: 1
    property bool cells: true
    property bool halo: true
    property real length: face.lay.len

    implicitWidth: face.turned ? face.cross : face.length
    implicitHeight: face.turned ? face.length : face.cross

    readonly property var lay: {
        const a = []
        const c = []
        const w = []
        const n = face.track ? face.track.count : 0
        let x = face.pad + face.endRoom(n, false)
        for (let i = 0; i < n; i++) {
            const v = Math.max(0, face.track.slot(i).vis)
            const wide = Math.max(0, face.cellW(i)) * v
            a.push(x)
            w.push(wide)
            c.push(x + wide / 2)
            x += wide + face.gap * v
        }
        return { a: a, c: c, w: w, len: n > 0 ? Math.max(0, x - face.gap + face.pad + face.endRoom(n, true) * face.tailRoom) : 0 }
    }

    function endRoom(n, fromEnd) {
        let sum = 0
        let rest = 1
        for (let j = 0; j < n && rest > 0.001; j++) {
            const i = fromEnd ? n - 1 - j : j
            const v = Math.max(0, Math.min(1, face.track.slot(i).vis))
            sum += rest * v * Math.max(0, face.hug - face.cellW(i)) / 2
            rest *= 1 - v
        }
        return sum
    }

    function mid(i) {
        return face.lay.c[i] ?? 0
    }

    function wide(i) {
        return face.lay.w[i] ?? 0
    }

    function at(p) {
        const c = face.lay.c
        if (c.length < 2)
            return c[0] ?? 0
        const i = Math.max(0, Math.min(c.length - 2, Math.floor(p)))
        return c[i] + (c[i + 1] - c[i]) * (p - i)
    }

    property real fromC: 0
    property real fromW: 0
    readonly property real goalC: face.mid(face.track ? face.track.index : 0)
    readonly property real goalW: face.wide(face.track ? face.track.index : 0)
    readonly property real markC: face.fromC + (face.goalC - face.fromC) * (face.track ? face.track.prog : 1)
    readonly property real markW: face.fromW + (face.goalW - face.fromW) * (face.track ? face.track.prog : 1)

    Connections {
        target: face.track
        function onLeaving() {
            const c = face.markC
            const w = face.markW
            face.fromC = c
            face.fromW = w
        }
    }

    Repeater {
        model: face.cells && face.track ? face.track.count : 0
        delegate: Item {
            id: hit
            required property int index
            readonly property var slot: face.track.slot(hit.index)
            readonly property real reach: face.wide(hit.index) + face.gap * hit.slot.vis

            BarWsPart {
                face: hit.parent
                mid: face.mid(hit.index)
                len: Math.max(20 * face.k, face.wide(hit.index))
                thick: 24 * face.k
                startR: 9 * face.k
                color: Colors.surfaceText
                opacity: face.halo ? 0.12 * hit.slot.hov * (1 - hit.slot.lit) : 0
            }

            MouseArea {
                id: area
                enabled: hit.slot.vis > 0.5
                x: face.turned ? 0 : face.mid(hit.index) - hit.reach / 2
                y: face.turned ? face.mid(hit.index) - hit.reach / 2 : 0
                width: face.turned ? face.cross : hit.reach
                height: face.turned ? hit.reach : face.cross
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: {
                    if (area.containsMouse)
                        face.track.hover = hit.index
                    else if (face.track.hover === hit.index)
                        face.track.hover = -1
                }
                onClicked: face.track.go(hit.slot)
            }
        }
    }
}
