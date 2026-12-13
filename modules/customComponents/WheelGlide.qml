import QtQuick

Item {
    id: glider

    required property Flickable flick
    property real minY: 0
    property real maxY: 0
    property real step: 110
    property real glideY: 0
    readonly property bool gliding: glideAnim.running

    visible: false

    function stop() {
        glideAnim.stop()
    }

    function wheel(event) {
        const f = glider.flick
        if (glider.maxY - glider.minY <= 1)
            return
        if ((event.phase ?? 0) > 0 && event.pixelDelta.y !== 0) {
            glideAnim.stop()
            f.contentY = Math.max(glider.minY, Math.min(glider.maxY, f.contentY - event.pixelDelta.y))
            return
        }
        const delta = event.angleDelta.y !== 0 ? event.angleDelta.y / 120 * glider.step : event.pixelDelta.y * 4
        if (!glideAnim.running) {
            f.cancelFlick()
            glider.glideY = f.contentY
            glideAnim.goal = f.contentY
        }
        glideAnim.goal = Math.max(glider.minY, Math.min(glider.maxY, glideAnim.goal - delta))
        glideAnim.start()
    }

    FrameAnimation {
        id: glideAnim
        property real goal: 0
        onTriggered: {
            const f = glider.flick
            if (Math.abs(f.contentY - Math.round(glider.glideY)) > 1) {
                glideAnim.stop()
                return
            }
            const d = glideAnim.goal - glider.glideY
            if (Math.abs(d) < 0.5) {
                f.contentY = Math.round(glideAnim.goal)
                glideAnim.stop()
                return
            }
            glider.glideY += d * (1 - Math.exp(-Math.min(frameTime, 0.05) * 13))
            f.contentY = Math.round(glider.glideY)
        }
    }
}
