pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings

Scope {
    id: root

    readonly property bool ready: GlobalStates.wallpaperShown || WallpaperTheme.wallpaperScreen === ""
    readonly property string markPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nebula-arrival-"
        + (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "session")
    property bool decided: false
    property bool splashSent: false
    readonly property bool letGo: root.ready && root.decided

    function freeSplash() {
        if (root.splashSent || !ServiceArrival.splashLogin)
            return
        root.splashSent = true
        Quickshell.execDetached(["qs", "ipc", "-p", Quickshell.shellDir + "/splash.qml", "call", "splash", "reveal"])
    }

    onLetGoChanged: if (root.letGo) release.restart()

    function begin(soft) {
        if (ServiceFarewell.busy) {
            ServiceArrival.finish()
            return
        }
        ServiceArrival.hold(soft)
        if (root.ready)
            settle.restart()
    }

    function decide(seen) {
        if (root.decided)
            return
        root.decided = true
        const me = String(Quickshell.processId)
        const same = seen && mark.text().trim() === me
        if (!same)
            mark.setText(me)
        if (same || ServiceArrival.chosen === "off") {
            ServiceArrival.finish()
            return
        }
        root.begin(seen)
    }

    onReadyChanged: if (root.ready && ServiceArrival.waiting) settle.restart()

    Connections {
        target: ServiceArrival
        function onPreviewRequested(soft) {
            root.begin(soft)
        }
    }

    FileView {
        id: mark
        path: root.markPath
        blockLoading: true
        printErrors: false
        onLoaded: root.decide(true)
        onLoadFailed: root.decide(false)
    }

    IpcHandler {
        target: "arrival"

        function preview(): void {
            root.begin(false)
        }

        function soft(): void {
            root.begin(true)
        }
    }

    Timer {
        id: settle
        interval: ServiceArrival.lead ? 750 : 650
        onTriggered: ServiceArrival.play()
    }

    Timer {
        id: release
        interval: 120
        onTriggered: root.freeSplash()
    }

    Timer {
        interval: 9000
        running: ServiceArrival.splashLogin && !root.splashSent
        onTriggered: root.freeSplash()
    }

    Variants {
        model: !ServiceArrival.idle && ServiceArrival.pending === "seeds" ? Quickshell.screens : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:arrival"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property bool live: ServiceArrival.playing && ServiceArrival.style === "seeds"
            readonly property var dots: win.live ? ServiceArrival.seeds(win.modelData.name, win.width, win.height) : []
            readonly property var sc: win.live ? ServiceArrival.scene() : null

            Repeater {
                model: win.dots.length

                Rectangle {
                    id: dot

                    required property int index
                    readonly property var d: win.dots[dot.index] ?? null

                    x: dot.d ? dot.d.x - dot.d.s / 2 : 0
                    y: dot.d ? dot.d.y - dot.d.s / 2 : 0
                    width: dot.d ? dot.d.s : 0
                    height: dot.width
                    radius: dot.width / 2
                    color: Colors.primary
                    opacity: dot.d ? dot.d.op : 0
                }
            }

            Rectangle {
                readonly property real size: win.sc ? 26 * win.sc.logo : 0
                visible: !ServiceArrival.soft && win.sc !== null && win.sc.logoOp > 0.01
                x: Math.round(win.width / 2 - size / 2)
                y: Math.round(win.height / 2 - size / 2)
                width: size
                height: size
                radius: size / 2
                color: "transparent"
                border.width: 3
                border.color: Colors.primary
                opacity: win.sc ? win.sc.logoOp : 0
            }
        }
    }
}
