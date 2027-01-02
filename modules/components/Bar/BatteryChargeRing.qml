import QtQuick
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property real level: 0
    property bool charging: false
    property bool whole: false
    property color ink: "black"
    property real thickness: 9
    property int waves: 14

    readonly property bool rippling: root.charging && !root.whole

    property real sweep: root.whole ? 360 : Math.min(347, Math.max(0, root.level) * 360)
    Behavior on sweep { SpatialAnim { speed: "slow" } }

    property real waveHeight: root.whole ? 2.4 : root.charging ? 2.8 : 0
    Behavior on waveHeight { EffectsAnim { speed: "slow" } }

    property real travel: 0
    readonly property int travelStep: Math.floor(root.travel * 96)
    NumberAnimation on travel {
        from: 0
        to: 1
        duration: 2400
        loops: Animation.Infinite
        running: root.visible && root.rippling && M3Motion.speed > 0
    }

    onSweepChanged: ringCanvas.requestPaint()
    onWaveHeightChanged: ringCanvas.requestPaint()
    onTravelStepChanged: ringCanvas.requestPaint()
    onWholeChanged: ringCanvas.requestPaint()
    onInkChanged: ringCanvas.requestPaint()
    onVisibleChanged: if (root.visible) ringCanvas.requestPaint()

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const c = width / 2, r = c - 13, rad = Math.PI / 180
            const sweep = Math.min(360, root.sweep)
            const closed = sweep >= 359.5
            const phase = root.rippling ? root.travelStep / 96 * Math.PI * 2 : 0

            ctx.lineWidth = root.thickness
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = root.ink
            ctx.fillStyle = root.ink

            const trackFrom = sweep + 13
            if (trackFrom < 347.8) {
                ctx.globalAlpha = 0.2
                ctx.beginPath()
                ctx.arc(c, c, r, (trackFrom - 90) * rad, (348 - 90) * rad)
                ctx.stroke()
                ctx.globalAlpha = 1
            }
            if (sweep < 330) {
                ctx.beginPath()
                ctx.arc(c + r * Math.cos(-102 * rad), c + r * Math.sin(-102 * rad), 2.6, 0, Math.PI * 2)
                ctx.fill()
            }
            if (sweep < 0.4)
                return

            const steps = Math.max(3, Math.ceil(sweep))
            ctx.beginPath()
            for (var i = 0; i <= steps; i++) {
                const turn = sweep * i / steps
                const ease = closed ? 1 : Math.max(0, Math.min(1, turn / 14, (sweep - turn) / 14))
                const rr = r + root.waveHeight * ease * Math.sin(turn / 360 * root.waves * Math.PI * 2 - phase)
                const a = (turn - 90) * rad
                if (i === 0)
                    ctx.moveTo(c + rr * Math.cos(a), c + rr * Math.sin(a))
                else
                    ctx.lineTo(c + rr * Math.cos(a), c + rr * Math.sin(a))
            }
            if (closed)
                ctx.closePath()
            ctx.stroke()
        }
    }
}
