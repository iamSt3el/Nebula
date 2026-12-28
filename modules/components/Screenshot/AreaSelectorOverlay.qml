pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings
import qs.modules.services

Scope {
    id: pick

    property bool alive: false
    property bool leaving: false
    property bool taking: false
    property bool clear: false
    property bool handedOff: false
    property bool fromTools: false
    property real out: 0

    property string kind: "shot"
    property string target: "area"
    property string pointerScreen: ""

    property string areaScreen: ""
    property real areaX: 0
    property real areaY: 0
    property real areaW: 0
    property real areaH: 0
    property bool fresh: false

    property var job: null
    property var frames: ({})

    readonly property bool frozen: ServiceTools.freeze && pick.kind !== "rec"
    readonly property bool instant: SettingsConfig.screenshot?.adjust !== true

    signal takeRequested(string kind)

    function setArea(name, x0, y0, x1, y1) {
        pick.areaScreen = name
        pick.areaX = Math.round(x0)
        pick.areaY = Math.round(y0)
        pick.areaW = Math.max(1, Math.round(x1) - Math.round(x0))
        pick.areaH = Math.max(1, Math.round(y1) - Math.round(y0))
    }

    function clearArea() {
        pick.areaW = 0
        pick.areaH = 0
        pick.areaScreen = ""
    }

    function hit(x, y) {
        const l = pick.areaX, t = pick.areaY, r = l + pick.areaW, b = t + pick.areaH, e = 12
        if (x < l - e || x > r + e || y < t - e || y > b + e)
            return ""
        const nearX = Math.min(e, pick.areaW / 4), nearY = Math.min(e, pick.areaH / 4)
        const h = x < l + nearX ? "l" : x > r - nearX ? "r" : ""
        const v = y < t + nearY ? "t" : y > b - nearY ? "b" : ""
        return h + v || "m"
    }

    function key(event) {
        if (event.key === Qt.Key_Escape) {
            pick.cancel()
            return true
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            pick.takeNow()
            return true
        }
        const step = event.modifiers & Qt.ShiftModifier ? 10 : 1
        const dx = event.key === Qt.Key_Left ? -step : event.key === Qt.Key_Right ? step : 0
        const dy = event.key === Qt.Key_Up ? -step : event.key === Qt.Key_Down ? step : 0
        if ((dx === 0 && dy === 0) || pick.target !== "area" || pick.areaW <= 0)
            return false
        const s = Quickshell.screens.find(s => s.name === pick.areaScreen)
        if (!s)
            return false
        if (event.modifiers & Qt.ControlModifier) {
            pick.areaW = Math.max(8, Math.min(s.width - pick.areaX, pick.areaW + dx))
            pick.areaH = Math.max(8, Math.min(s.height - pick.areaY, pick.areaH + dy))
        } else {
            pick.areaX = Math.max(0, Math.min(s.width - pick.areaW, pick.areaX + dx))
            pick.areaY = Math.max(0, Math.min(s.height - pick.areaH, pick.areaY + dy))
        }
        return true
    }

    function begin() {
        outAnim.stop()
        goTimer.stop()
        pick.alive = false
        const m = GlobalStates.areaSelectMode
        pick.kind = m === "ocr" ? "ocr" : m.endsWith("recording") ? "rec" : "shot"
        pick.target = m.startsWith("window") ? "window" : m.startsWith("screen-") ? "screen" : "area"
        pick.pointerScreen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
        pick.clearArea()
        pick.fresh = false
        pick.leaving = false
        pick.taking = false
        pick.handedOff = false
        pick.clear = false
        pick.job = null
        pick.frames = {}
        pick.out = 0
        pick.fromTools = GlobalStates.toolsWidgetShown
        pick.alive = true
        clearTimer.restart()
        pick.checkClear()
    }

    function checkClear() {
        if (pick.alive && pick.fromTools && !GlobalStates.toolsWidgetShown)
            pick.clear = true
    }

    Timer {
        id: clearTimer
        interval: pick.fromTools ? M3Motion.scaled(900) : M3Motion.panel.closeDuration + 80
        onTriggered: pick.clear = true
    }

    Connections {
        target: GlobalStates
        function onAreaSelectOpenChanged() {
            if (GlobalStates.areaSelectOpen)
                pick.begin()
            else if (pick.alive && !pick.leaving)
                pick.leave(false)
        }
        function onToolsWidgetShownChanged() {
            pick.checkClear()
        }
    }

    function takeNow() {
        pick.takeRequested(pick.kind)
    }

    function copyText() {
        pick.takeRequested("ocr")
    }

    function cancel() {
        pick.leave(false)
    }

    function leave(took) {
        pick.taking = took
        pick.leaving = true
        outAnim.duration = took ? M3Motion.scaled(650) : M3Motion.scaled(200)
        outAnim.restart()
        GlobalStates.areaSelectOpen = false
    }

    function take(job) {
        if (pick.leaving)
            return
        pick.job = job
        pick.leave(true)
        if (pick.frozen)
            pick.flush()
        else
            goTimer.restart()
        lateTimer.restart()
    }

    function frameSaved(name, path) {
        pick.frames = Object.assign({}, pick.frames, { [name]: path })
        pick.flush()
    }

    function flush() {
        const j = pick.job
        const path = j ? pick.frames[j.output] : ""
        if (!j || !pick.frozen || !path)
            return
        pick.job = null
        pick.handedOff = true
        if (j.kind === "ocr") ServiceTools.frozenOcr(path, j.crop)
        else ServiceTools.frozenShot(path, j.crop, j.rect)
        pick.finish()
    }

    function finish() {
        if (pick.leaving && !outAnim.running && !pick.job)
            pick.alive = false
    }

    Timer {
        id: goTimer
        interval: 160
        onTriggered: {
            if (!pick.clear) {
                goTimer.restart()
                return
            }
            const j = pick.job
            pick.job = null
            if (!j)
                return
            const whole = j.target === "screen"
            const geo = j.rect.x + "," + j.rect.y + " " + j.rect.w + "x" + j.rect.h
            if (j.kind === "ocr") ServiceTools.ocrArea(geo)
            else if (j.kind === "rec") {
                if (whole) ServiceTools.toggleRecording("Screen", j.output)
                else ServiceTools.startWithGeometry(j.target === "window" ? "Window" : "Area", geo)
            }
            else if (whole) ServiceTools.takeScreenshot("Screen", j.output, true)
            else ServiceTools.takeAreaScreenshot(geo, true)
            pick.finish()
        }
    }

    Timer {
        id: lateTimer
        interval: 2500
        onTriggered: if (pick.job) goTimer.restart()
    }

    NumberAnimation {
        id: outAnim
        target: pick
        property: "out"
        from: 0
        to: 1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        onFinished: Qt.callLater(pick.finish)
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: slot
            required property var modelData
            active: pick.alive
            sourceComponent: CaptureColourScreen {
                screen: slot.modelData
                picker: pick
            }
        }
    }
}
