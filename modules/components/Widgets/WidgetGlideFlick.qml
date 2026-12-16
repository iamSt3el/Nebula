import QtQuick

Flickable {
    id: flick

    property real stepPx: 100
    property real glideX: 0
    readonly property real maxX: Math.max(0, flick.contentWidth - flick.width)

    clip: true
    flickableDirection: Flickable.HorizontalFlick

    function scroll(event) {
        if (flick.maxX <= 0)
            return
        if ((event.phase ?? 0) > 0 && (event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0)) {
            glide.stop()
            const p = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y
            flick.contentX = Math.max(0, Math.min(flick.maxX, flick.contentX - p))
            return
        }
        const a = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
        if (!glide.running) {
            flick.cancelFlick()
            flick.glideX = flick.contentX
            glide.goal = flick.contentX
        }
        glide.goal = Math.max(0, Math.min(flick.maxX, glide.goal - a / 120 * flick.stepPx))
        glide.start()
    }

    FrameAnimation {
        id: glide
        property real goal: 0
        onTriggered: {
            const d = glide.goal - flick.glideX
            if (Math.abs(d) < 0.5) {
                flick.contentX = Math.round(glide.goal)
                glide.stop()
                return
            }
            flick.glideX += d * (1 - Math.exp(-Math.min(frameTime, 0.05) * 14))
            flick.contentX = Math.round(flick.glideX)
        }
    }

    onMovementStarted: glide.stop()

    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => flick.scroll(event)
    }
}
