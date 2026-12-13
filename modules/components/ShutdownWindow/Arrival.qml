pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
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
}
