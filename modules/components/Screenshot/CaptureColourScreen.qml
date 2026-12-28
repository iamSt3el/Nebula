import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.utils
import "../../utils/WindowRects.js" as WindowRects

PanelWindow {
    id: overlay

    required property var picker

    readonly property string name: overlay.screen?.name ?? ""
    readonly property var hyprMonitor: Hyprland.monitorFor(overlay.screen)
    readonly property bool leaving: overlay.picker.leaving
    readonly property bool frozenMode: overlay.picker.frozen
    readonly property string target: overlay.picker.target
    readonly property bool pointerHere: overlay.picker.pointerScreen === overlay.name
    readonly property bool areaHere: overlay.target === "area" && overlay.picker.areaScreen === overlay.name
    readonly property bool hasArea: overlay.areaHere && overlay.picker.areaW > 0
    readonly property bool dragging: overlay.grip !== "" && overlay.areaHere
    readonly property bool usable: shade.visible || overlay.gaveUp
    readonly property bool chosenHere: overlay.target === "area" ? overlay.hasArea : overlay.pointerHere && overlay.goal !== null

    property bool gaveUp: false
    property string wanted: ""
    onUsableChanged: {
        if (overlay.usable && overlay.wanted !== "")
            overlay.take(overlay.wanted)
    }
    property string framePath: ""
    property string grip: ""
    property point pressAt: Qt.point(0, 0)
    property rect pressArea: Qt.rect(0, 0, 0, 0)
    property point pointer: Qt.point(-1, -1)
    property int windowIdx: -1

    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !overlay.leaving && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor === overlay.hyprMonitor)
                                 ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property Region allInput: Region { item: scene }
    property Region noInput: Region {}
    mask: overlay.leaving ? overlay.noInput : overlay.allInput

    readonly property var windowList: {
        const mon = overlay.hyprMonitor
        if (!mon)
            return []
        const rects = WindowRects.onMonitor(Hyprland.toplevels.values, mon, overlay.width, overlay.height,
                                            WindowRects.workspaceIds(mon, true), 8, 8)
        const special = mon.lastIpcObject?.specialWorkspace?.id ?? 0
        const rank = r => ((r.ipc.workspace?.id ?? 0) === special && special !== 0 ? 0 : 4)
                        + (r.ipc.fullscreen > 0 ? 0 : r.ipc.floating ? 1 : 2)
        return rects.sort((a, b) => rank(a) - rank(b) || (a.ipc.focusHistoryID ?? 99) - (b.ipc.focusHistoryID ?? 99))
    }

    function windowAt(x, y) {
        return overlay.windowList.findIndex(w => x >= w.x && x < w.x + w.w && y >= w.y && y < w.y + w.h)
    }

    function refreshWindow() {
        if (overlay.pointer.x >= 0) {
            const i = overlay.windowAt(overlay.pointer.x, overlay.pointer.y)
            if (i >= 0 || overlay.windowIdx >= overlay.windowList.length)
                overlay.windowIdx = i
        } else {
            overlay.windowIdx = overlay.windowList.findIndex(w => w.toplevel.activated)
        }
    }

    onWindowListChanged: overlay.refreshWindow()
    onTargetChanged: {
        if (overlay.target === "window") {
            Hyprland.refreshToplevels()
            overlay.refreshWindow()
        }
    }

    readonly property var goal: {
        if (overlay.target === "area")
            return overlay.hasArea ? { x: overlay.picker.areaX, y: overlay.picker.areaY,
                                       w: overlay.picker.areaW, h: overlay.picker.areaH } : null
        if (!overlay.pointerHere)
            return null
        if (overlay.target === "screen")
            return { x: 0, y: 0, w: overlay.width, h: overlay.height }
        const w = overlay.windowList[overlay.windowIdx]
        return w ? { x: w.x, y: w.y, w: w.w, h: w.h } : null
    }

    property var from: ({ x: 0, y: 0, w: 0, h: 0 })
    property var to: ({ x: 0, y: 0, w: 0, h: 0 })

    readonly property rect shown: {
        const t = slide.value, a = overlay.from, b = overlay.to
        const w = Math.max(0, a.w + (b.w - a.w) * t), h = Math.max(0, a.h + (b.h - a.h) * t)
        return Qt.rect(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, w, h)
    }

    readonly property real spread: overlay.chosenHere && overlay.picker.taking ? overlay.picker.out : 0
    readonly property rect hole: {
        const r = overlay.shown, q = overlay.spread
        if (q <= 0)
            return r
        const grow = q * Math.max(r.x, r.y, overlay.width - r.x - r.width, overlay.height - r.y - r.height) + 24 * Math.min(1, q * 12)
        return Qt.rect(r.x - grow, r.y - grow, r.width + 2 * grow, r.height + 2 * grow)
    }

    onGoalChanged: {
        const g = overlay.goal
        if (overlay.leaving)
            return
        if (g && overlay.grip !== "") {
            overlay.from = g
            overlay.to = g
            return
        }
        const r = overlay.shown
        const here = { x: r.x, y: r.y, w: r.width, h: r.height }
        const next = g ?? { x: here.x + here.w / 2, y: here.y + here.h / 2, w: 0, h: 0 }
        if (next.x === overlay.to.x && next.y === overlay.to.y && next.w === overlay.to.w && next.h === overlay.to.h)
            return
        overlay.from = here.w > 0 ? here : { x: next.x + next.w / 2, y: next.y + next.h / 2, w: 0, h: 0 }
        overlay.to = next
        slide.snap(0)
        slide.to = 0
        slide.to = 1
    }

    M3Spring {
        id: slide
        to: 1
        damping: 0.9
        epsilon: 0.0005
    }

    M3Spring {
        id: corner
        to: overlay.grip !== "" ? 0 : 10
        speed: "effects"
        epsilon: 0.05
    }

    function physCrop(x, y, w, h) {
        const sw = frame.sourceSize.width > 0 ? frame.sourceSize.width : overlay.width
        const sh = frame.sourceSize.height > 0 ? frame.sourceSize.height : overlay.height
        const kx = sw / overlay.width
        const ky = sh / overlay.height
        const x0 = Math.max(0, Math.min(sw - 1, Math.round(x * kx)))
        const y0 = Math.max(0, Math.min(sh - 1, Math.round(y * ky)))
        const x1 = Math.max(x0 + 1, Math.min(sw, Math.round((x + w) * kx)))
        const y1 = Math.max(y0 + 1, Math.min(sh, Math.round((y + h) * ky)))
        return (x1 - x0) + "x" + (y1 - y0) + "+" + x0 + "+" + y0
    }

    function take(kind) {
        const g = overlay.goal
        if (!g || overlay.leaving)
            return
        if (overlay.frozenMode && !overlay.usable) {
            overlay.wanted = kind
            return
        }
        const whole = overlay.target === "screen"
        overlay.picker.take({
            kind: kind,
            target: overlay.target,
            output: overlay.name,
            crop: whole ? "" : overlay.physCrop(g.x, g.y, g.w, g.h),
            rect: { x: overlay.screen.x + Math.round(g.x), y: overlay.screen.y + Math.round(g.y),
                    w: Math.round(g.w), h: Math.round(g.h) }
        })
    }

    Connections {
        target: overlay.picker
        function onTakeRequested(kind) {
            if (overlay.chosenHere)
                overlay.take(kind)
        }
    }

    onFramePathChanged: overlay.picker.frameSaved(overlay.name, overlay.framePath)
    Component.onCompleted: {
        if (overlay.target === "window")
            Hyprland.refreshToplevels()
    }
    Component.onDestruction: {
        if (overlay.framePath !== "" && !overlay.picker.handedOff)
            Quickshell.execDetached(["rm", "-f", overlay.framePath])
    }

    Timer {
        interval: 34
        running: overlay.picker.clear && !overlay.leaving && (overlay.frozenMode || !dimIn.running)
        onTriggered: frame.captureSource = overlay.screen
    }

    Timer {
        interval: 1500
        running: overlay.picker.clear && !frame.hasContent
        onTriggered: overlay.gaveUp = true
    }

    Timer {
        id: saveTimer
        interval: 16
        onTriggered: {
            const path = ServiceTools.freezeFramePath(overlay.name)
            const size = frame.sourceSize.width > 0 ? frame.sourceSize : Qt.size(frame.width, frame.height)
            frame.grabToImage(result => {
                if (result.saveToFile(path))
                    overlay.framePath = path
            }, size)
        }
    }

    Item {
        id: scene
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (overlay.picker.key(event))
                event.accepted = true
        }

        ScreencopyView {
            id: frame
            anchors.fill: parent
            visible: false
            live: false
            paintCursor: false
            onHasContentChanged: if (hasContent && overlay.frozenMode) saveTimer.start()
        }

        ShaderEffectSource {
            id: still
            anchors.fill: parent
            visible: false
            sourceItem: frame
            live: false
            textureSize: frame.sourceSize
        }

        Timer {
            id: stillTimer
            interval: 1
            running: frame.hasContent
            onTriggered: {
                if (overlay.leaving)
                    return
                still.scheduleUpdate()
                shade.visible = true
                grey.to = 1
            }
        }

        M3Spring {
            id: grey
            to: 0
            speed: "effects"
        }

        Rectangle {
            id: early
            anchors.fill: parent
            visible: !overlay.frozenMode && !shade.visible && !overlay.picker.taking
            color: "black"
            opacity: dimIn.value * (1 - overlay.picker.out)

            NumberAnimation {
                id: dimIn
                property real value: 0
                target: dimIn
                property: "value"
                from: 0
                to: 0.5
                duration: M3Motion.scaled(120)
                running: true
            }
        }

        ShaderEffect {
            id: shade
            anchors.fill: parent
            visible: false
            property var source: still
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector4d holeRect: Qt.vector4d(overlay.hole.x, overlay.hole.y, overlay.hole.width, overlay.hole.height)
            property real holeRadius: corner.value + overlay.spread * 40
            property real greyAmount: grey.value * (1 - (overlay.spread > 0 ? 0 : overlay.picker.out))
            property real greyLight: overlay.frozenMode ? 0.5 : 1
            property real colourLift: overlay.frozenMode ? 1 : 1 + (overlay.spread > 0 ? 0 : overlay.picker.out)
            property real keepStill: overlay.frozenMode ? 1 : 0
            fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/capturegrey.frag.qsb"))
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            readonly property string hot: overlay.grip !== "" ? overlay.grip
                : overlay.hasArea ? overlay.picker.hit(overlay.pointer.x, overlay.pointer.y) : ""

            cursorShape: overlay.target !== "area" ? Qt.PointingHandCursor
                : mouse.hot === "m" ? (mouse.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                : mouse.hot === "l" || mouse.hot === "r" ? Qt.SizeHorCursor
                : mouse.hot === "t" || mouse.hot === "b" ? Qt.SizeVerCursor
                : mouse.hot === "lt" || mouse.hot === "rb" ? Qt.SizeFDiagCursor
                : mouse.hot === "rt" || mouse.hot === "lb" ? Qt.SizeBDiagCursor
                : Qt.CrossCursor

            function track(m) {
                overlay.pointer = Qt.point(Math.max(0, Math.min(overlay.width, m.x)), Math.max(0, Math.min(overlay.height, m.y)))
                if (overlay.grip === "")
                    overlay.picker.pointerScreen = overlay.name
                if (overlay.target === "window")
                    overlay.windowIdx = overlay.windowAt(overlay.pointer.x, overlay.pointer.y)
            }

            onEntered: overlay.picker.pointerScreen = overlay.name

            onPressed: m => {
                if (m.button === Qt.RightButton) {
                    overlay.picker.cancel()
                    return
                }
                mouse.track(m)
                if (overlay.target !== "area")
                    return
                overlay.pressAt = overlay.pointer
                overlay.pressArea = Qt.rect(overlay.picker.areaX, overlay.picker.areaY, overlay.picker.areaW, overlay.picker.areaH)
                overlay.grip = (overlay.hasArea ? overlay.picker.hit(overlay.pointer.x, overlay.pointer.y) : "") || "new"
            }

            onPositionChanged: m => {
                mouse.track(m)
                if (overlay.grip === "" || !(m.buttons & Qt.LeftButton))
                    return
                const p = overlay.pointer, s = overlay.pressAt, a = overlay.pressArea
                if (overlay.grip === "new") {
                    if (Math.hypot(p.x - s.x, p.y - s.y) < 5 && !overlay.picker.fresh)
                        return
                    overlay.picker.fresh = true
                    overlay.picker.setArea(overlay.name, Math.min(s.x, p.x), Math.min(s.y, p.y), Math.max(s.x, p.x), Math.max(s.y, p.y))
                } else if (overlay.grip === "m") {
                    const x = Math.max(0, Math.min(overlay.width - a.width, a.x + p.x - s.x))
                    const y = Math.max(0, Math.min(overlay.height - a.height, a.y + p.y - s.y))
                    overlay.picker.setArea(overlay.name, x, y, x + a.width, y + a.height)
                } else {
                    const g = overlay.grip
                    const x0 = g.includes("l") ? a.x + p.x - s.x : a.x, x1 = g.includes("r") ? a.right + p.x - s.x : a.right
                    const y0 = g.includes("t") ? a.y + p.y - s.y : a.y, y1 = g.includes("b") ? a.bottom + p.y - s.y : a.bottom
                    overlay.picker.setArea(overlay.name, Math.max(0, Math.min(x0, x1)), Math.max(0, Math.min(y0, y1)),
                                           Math.min(overlay.width, Math.max(x0, x1)), Math.min(overlay.height, Math.max(y0, y1)))
                }
            }

            function drop() {
                const fresh = overlay.picker.fresh
                overlay.grip = ""
                overlay.picker.fresh = false
                if (overlay.hasArea && (overlay.picker.areaW < 8 || overlay.picker.areaH < 8))
                    overlay.picker.clearArea()
                else if (fresh && overlay.picker.instant)
                    overlay.picker.takeNow()
            }

            onReleased: m => { if (m.button === Qt.LeftButton && overlay.grip !== "") mouse.drop() }
            onCanceled: if (overlay.grip !== "") mouse.drop()
            onClicked: m => {
                if (m.button === Qt.LeftButton && overlay.target !== "area")
                    overlay.picker.takeNow()
            }
            onDoubleClicked: m => {
                if (m.button === Qt.LeftButton && overlay.hasArea && overlay.picker.hit(m.x, m.y) === "m")
                    overlay.picker.takeNow()
            }
        }

        Repeater {
            model: [[0, 0], [1, 0], [0, 1], [1, 1]]

            Rectangle {
                required property var modelData
                readonly property bool lit: overlay.hasArea && overlay.usable && !overlay.leaving && overlay.grip !== "new"
                                            && mouse.hot !== ""
                width: 10
                height: 10
                radius: 5
                x: Math.round(overlay.shown.x + modelData[0] * overlay.shown.width - width / 2)
                y: Math.round(overlay.shown.y + modelData[1] * overlay.shown.height - height / 2)
                color: Colors.primary
                border.width: 2
                border.color: Colors.surface
                opacity: lit ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { EffectsAnim { speed: "fast" } }
            }
        }

        CaptureToolbar {
            id: bar
            picker: overlay.picker
            compact: overlay.dragging
            hasArea: overlay.hasArea
            measure: overlay.chosenHere && overlay.goal
                     ? Math.round(overlay.goal.w) + " × " + Math.round(overlay.goal.h) : ""
            shown: overlay.usable && !overlay.leaving
                   && (overlay.target === "area" && overlay.picker.areaScreen !== "" ? overlay.areaHere : overlay.pointerHere)

            readonly property rect about: overlay.shown
            readonly property bool docked: overlay.target === "area" && overlay.hasArea
            readonly property real below: bar.about.y + bar.about.height + 16
            readonly property real above: bar.about.y - 16 - bar.height
            x: Math.round(Math.max(12, Math.min(overlay.width - width - 12,
                 (bar.docked ? bar.about.x + bar.about.width / 2 : overlay.width / 2) - width / 2)))
            y: Math.round(!bar.docked ? overlay.height - height - 88
                 : bar.below + height <= overlay.height - 12 ? bar.below
                 : bar.above >= 12 ? bar.above
                 : bar.about.y + bar.about.height - height - 16)
        }
    }
}
