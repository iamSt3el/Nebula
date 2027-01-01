import QtQuick
import qs.modules.utils

BarWsFace {
    id: wv

    hug: 24 * wv.k
    cellW: i => 24 * wv.k

    readonly property real head: wv.at(wv.track.pos)
    readonly property real amp: 4 * wv.k * wv.track.travel
    readonly property real clear: 14 * wv.k * wv.track.presence

    property real phase: 0
    NumberAnimation on phase {
        from: 0
        to: 2 * Math.PI
        duration: 700
        loops: Animation.Infinite
        running: wv.visible && wv.track.travel > 0.01
    }

    Canvas {
        id: line
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property var key: [wv.head, wv.phase, wv.amp, wv.length, wv.turned, wv.clear,
                                    Colors.primary, Colors.secondaryContainer, width, height]
        onKeyChanged: line.requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const k = wv.k
            const c = wv.cross / 2
            const lam = 14 * k
            const turned = wv.turned
            function pt(a, o, first) {
                const x = turned ? c + o : a
                const y = turned ? a : c + o
                if (first)
                    ctx.moveTo(x, y)
                else
                    ctx.lineTo(x, y)
            }
            ctx.lineWidth = 4 * k
            ctx.lineCap = "round"
            ctx.lineJoin = "round"

            const s0 = 6 * k
            const s1 = wv.head - wv.clear
            if (s1 > s0) {
                ctx.strokeStyle = wv.track.mix(Colors.secondaryContainer, Colors.primary, wv.track.presence)
                ctx.beginPath()
                for (let a = s0; ; a = Math.min(s1, a + 1.5)) {
                    const fade = Math.min(1, (s1 - a) / (lam * 0.75))
                    pt(a, wv.amp * fade * Math.sin(a / lam * 2 * Math.PI - wv.phase), a === s0)
                    if (a >= s1)
                        break
                }
                ctx.stroke()
            }

            const t0 = Math.max(6 * k, wv.head + wv.clear)
            const t1 = wv.length - 6 * k
            if (t1 > t0) {
                ctx.strokeStyle = Colors.secondaryContainer
                ctx.beginPath()
                pt(t0, 0, true)
                pt(t1, 0, false)
                ctx.stroke()
            }
        }
    }

    Repeater {
        model: wv.track.count
        delegate: BarWsPart {
            id: dot
            required property int index
            readonly property var slot: wv.track.slot(dot.index)
            readonly property real ahead: wv.track.clamp01((dot.mid - wv.head - wv.clear + 2 * wv.k) / (4 * wv.k) + 1 - wv.track.presence)
            readonly property real behind: wv.track.clamp01(((wv.head - dot.mid) / wv.k - 12) / 4)
            face: wv
            mid: wv.mid(dot.index)
            len: (4.4 + 3.6 * dot.slot.occ) * wv.k
            thick: len
            color: dot.slot.numTone
            opacity: wv.track.clamp01(dot.slot.vis) * Math.max(dot.ahead, 1 - wv.track.presence, dot.behind * dot.slot.urg)
        }
    }

    BarWsPart {
        face: wv
        mid: wv.head
        len: 20 * wv.k
        thick: 20 * wv.k
        color: Colors.primary
        opacity: wv.track.presence
    }

    BarWsNum {
        face: wv
        mid: wv.head
        size: 12
        text: wv.track.label
        color: Colors.primaryText
        opacity: wv.track.presence
    }
}
