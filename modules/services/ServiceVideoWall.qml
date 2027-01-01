pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import qs.modules.utils
import qs.modules.settings

Singleton {
    id: root

    readonly property var videoExts: ["mp4", "webm", "mkv", "mov", "m4v"]
    function isVideo(path) {
        const m = /\.([a-z0-9]+)$/i.exec(path ?? "")
        return !!m && root.videoExts.indexOf(m[1].toLowerCase()) >= 0
    }

    readonly property string engine: Quickshell.shellDir + "/plugins/VideoWall/build/nebula-videowall"
    readonly property string cli: Quickshell.shellDir + "/bin/nebula"
    readonly property string sock: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nebula-videowall.sock"

    readonly property var g: SettingsConfig.general
    readonly property bool enabled: root.g.videoWallpaper ?? true
    readonly property string pauseWhen: root.g.videoPauseWhen ?? "fullscreen"
    readonly property bool pauseOnBattery: root.g.videoPauseBattery ?? true
    readonly property int sleepAfter: root.g.videoSleepAfter ?? 20
    readonly property int fps: root.g.videoFps ?? 30
    readonly property string resolution: root.g.videoResolution ?? "screen"
    readonly property real speed: root.g.videoSpeed ?? 1
    readonly property bool convert: root.g.videoConvert ?? true

    readonly property string source: WallpaperTheme.sourceWallpaper
    readonly property bool sourceIsVideo: root.isVideo(root.source)
    readonly property bool built: Plugins.ready("video")
    readonly property bool wanted: root.sourceIsVideo && root.enabled && root.built && SettingsConfig.settingsReady
        && !SettingsConfig.greeterMode

    readonly property int targetHeight: {
        if (root.resolution === "720")
            return 720
        let h = 0
        for (const s of Quickshell.screens)
            h = Math.max(h, Math.ceil(s.height * s.devicePixelRatio))
        return h || 1080
    }
    readonly property string prepKey: root.source + "|" + root.targetHeight + "|" + root.fps + "|" + root.convert + "|q16"

    property string playable: ""
    property string playableKey: ""
    property bool preparing: false
    property bool converting: false
    property var previews: ({})
    property string failedFor: ""
    property string errorText: ""
    property bool gateOpen: false
    property bool userPaused: false

    property var views: ({})
    property bool handing: false
    property string snapshot: ""
    property string pendingSnap: ""
    property int snapSeq: 0
    property var snapScreens: ({})
    property bool stopping: false

    property string engineState: "off"
    readonly property bool running: engineProc.running
    readonly property bool playing: root.engineState === "playing"
    signal firstFrame()

    readonly property bool covered: {
        const mons = Hyprland.monitors?.values ?? []
        if (root.pauseWhen === "never" || mons.length === 0)
            return false
        return mons.every(m => {
            const ws = m.activeWorkspace
            if (!ws)
                return false
            return root.pauseWhen === "windows" ? (ws.toplevels?.values?.length ?? 0) > 0 : !!ws.hasFullscreen
        })
    }
    readonly property bool onBattery: root.pauseOnBattery && UPower.onBattery
    readonly property bool shouldPlay: !root.userPaused && !root.covered && !root.onBattery
        && !GlobalStates.sessionLocked && !ServiceGameMode.active
    readonly property string pauseReason: root.userPaused ? "Paused by you"
        : GlobalStates.sessionLocked ? "Paused while locked"
        : ServiceGameMode.active ? "Paused in game mode"
        : root.onBattery ? "Paused on battery"
        : root.covered ? (root.pauseWhen === "windows" ? "Paused behind windows" : "Paused behind a fullscreen window")
        : ""

    onSourceChanged: {
        if (engineProc.running && sockConn.connected && root.engineState !== "off" && !root.handing)
            root.beginHandoff()
        root.userPaused = false
        root.failedFor = ""
        root.errorText = ""
        root.gateOpen = false
        gate.restart()
        root.sync()
    }
    onPrepKeyChanged: {
        convDelay.stop()
        if (convProc.running && convProc.key !== root.prepKey)
            convProc.running = false
        Qt.callLater(root.prepare)
    }
    onWantedChanged: {
        Qt.callLater(root.prepare)
        root.sync()
    }
    onShouldPlayChanged: if (!root.handing) root.send(root.shouldPlay ? "play" : "pause")
    onSpeedChanged: root.send("speed " + root.speed)
    onSleepAfterChanged: root.send("sleepafter " + root.sleepAfter)

    Connections {
        target: Plugins
        function onBuilt(id) {
            if (id !== "video")
                return
            root.failedFor = ""
            root.errorText = ""
            root.sync()
        }
    }

    function wallpaperSettled() {
        if (root.snapshot !== "" && !root.handing) {
            Quickshell.execDetached(["rm", "-f", root.snapshot])
            root.snapshot = ""
        }
        if (root.gateOpen || !root.sourceIsVideo)
            return
        gate.stop()
        root.gateOpen = true
        Qt.callLater(root.sync)
    }

    Timer {
        id: gate
        interval: 2500
        running: true
        onTriggered: {
            root.gateOpen = true
            root.sync()
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.gateOpen = false
            gate.restart()
            root.sync()
        }
    }

    function prepCommand(cachedOnly) {
        return ["nice", "-n", "10", root.cli, "wallpaper", "video", "prepare", root.source,
            "--height", String(root.targetHeight), "--fps", String(root.fps)]
            .concat(root.convert ? [] : ["--no-convert"]).concat(cachedOnly ? ["--cached-only"] : [])
    }

    function prepare() {
        if (!root.wanted || root.playableKey === root.prepKey)
            return
        if (prepProc.running) {
            prepProc.again = true
            return
        }
        root.preparing = true
        prepProc.key = root.prepKey
        prepProc.src = root.source
        prepProc.command = root.prepCommand(true)
        prepProc.running = true
    }

    Process {
        id: prepProc
        property string key: ""
        property string src: ""
        property bool again: false
        stdout: StdioCollector { id: prepOut }
        onExited: code => {
            root.preparing = false
            const out = prepOut.text.trim().split("\n").pop()
            if (prepProc.key === root.prepKey) {
                if (code === 0 && out !== "") {
                    root.playable = out
                    root.playableKey = prepProc.key
                } else if (code === 3) {
                    root.playable = prepProc.src
                    root.playableKey = prepProc.key
                    convProc.key = prepProc.key
                    convProc.command = root.prepCommand(false)
                    root.converting = true
                    root.kickConvert()
                } else {
                    root.errorText = "Couldn't read this video"
                }
            }
            if (prepProc.again || prepProc.key !== root.prepKey) {
                prepProc.again = false
                Qt.callLater(root.prepare)
            }
            root.sync()
        }
    }

    onGateOpenChanged: root.kickConvert()

    function kickConvert() {
        if (!root.converting || convProc.running || !root.gateOpen)
            return
        convDelay.restart()
    }

    Timer {
        id: convDelay
        interval: 1500
        onTriggered: {
            if (GlobalStates.wallpaperMoves > 0)
                convDelay.restart()
            else if (root.converting && !convProc.running && root.gateOpen && convProc.key === root.prepKey)
                convProc.running = true
            else if (convProc.key !== root.prepKey)
                root.converting = false
        }
    }

    Process {
        id: convProc
        property string key: ""
        stdout: StdioCollector { id: convOut }
        onExited: code => {
            if (convProc.key !== root.prepKey) {
                root.kickConvert()
                return
            }
            root.converting = false
            const out = convOut.text.trim().split("\n").pop()
            if (code !== 0 || out === "" || out === root.playable)
                return
            if (engineProc.running && engineProc.file === root.playable) {
                engineProc.file = out
                root.send("next " + out)
            }
            root.playable = out
        }
    }

    function requestPreview(path) {
        if (!root.isVideo(path) || root.previews[path])
            return
        if (previewProc.running) {
            previewProc.next = path
            return
        }
        previewProc.target = path
        previewProc.command = ["nice", "-n", "10", root.cli, "wallpaper", "video", "preview", path]
        previewProc.running = true
    }

    Process {
        id: previewProc
        property string target: ""
        property string next: ""
        stdout: StdioCollector { id: previewOut }
        onExited: code => {
            const lines = previewOut.text.trim().split("\n")
            if (lines[0]) {
                const m = Object.assign({}, root.previews)
                m[previewProc.target] = { still: lines[0], anim: lines[1] ?? "" }
                root.previews = m
            }
            const n = previewProc.next
            previewProc.next = ""
            if (n !== "")
                Qt.callLater(() => root.requestPreview(n))
        }
    }

    Connections {
        target: ServiceArrival
        function onIdleChanged() {
            if (ServiceArrival.idle)
                root.sync()
        }
    }

    function setView(name, u, v, w, h) {
        const k = [u, v, w, h].map(x => Number(x).toFixed(5)).join(" ")
        if (root.views[name] === k)
            return
        const m = Object.assign({}, root.views)
        m[name] = k
        root.views = m
        root.send("view " + name + " " + k)
    }

    function beginHandoff() {
        const old = root.snapshot
        root.snapSeq++
        root.pendingSnap = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nebula-videowall-snap-" + root.snapSeq + ".ppm"
        root.snapScreens = ({})
        root.snapshot = ""
        root.handing = true
        if (old !== "")
            Quickshell.execDetached(["rm", "-f", old])
        root.send("pause")
        root.send("snap " + root.pendingSnap)
        handoff.restart()
    }

    function snapShown(name) {
        if (!root.handing || root.snapshot === "")
            return
        const m = Object.assign({}, root.snapScreens)
        m[name] = true
        root.snapScreens = m
        if (Quickshell.screens.every(s => m[s.name]))
            settle.restart()
    }

    Timer {
        id: settle
        interval: 120
        onTriggered: root.endHandoff()
    }

    function endHandoff() {
        handoff.stop()
        settle.stop()
        root.pendingSnap = ""
        if (root.snapshot !== "" && engineProc.running) {
            stopper.stop()
            root.stopping = false
            engineProc.running = false
        }
        root.handing = false
        root.sync()
    }

    Timer {
        id: handoff
        interval: 900
        onTriggered: {
            if (root.snapshot !== "") {
                root.endHandoff()
                return
            }
            root.pendingSnap = ""
            root.stopEngine()
        }
    }

    function stopEngine() {
        if (!engineProc.running)
            return
        if (!sockConn.connected) {
            engineProc.running = false
            return
        }
        if (root.stopping)
            return
        root.stopping = true
        root.send("fadeout 320")
        stopper.restart()
    }

    Timer {
        id: stopper
        interval: 700
        onTriggered: root.killEngine()
    }

    function killEngine() {
        stopper.stop()
        root.stopping = false
        if (engineProc.running)
            engineProc.running = false
        if (root.handing && root.snapshot === "")
            root.endHandoff()
    }

    function sync() {
        if (root.handing)
            return
        const want = root.wanted && root.gateOpen && root.playableKey === root.prepKey && root.playable !== ""
            && (ServiceArrival.idle || engineProc.running)
            && root.failedFor !== root.playable
        if (!want || (engineProc.running && engineProc.file !== root.playable)) {
            if (engineProc.running)
                root.stopEngine()
            else
                root.engineState = "off"
            return
        }
        if (engineProc.running)
            return
        engineProc.file = root.playable
        const viewArgs = []
        for (const name in root.views)
            viewArgs.push("--view", name + " " + root.views[name])
        engineProc.command = [root.engine, "--socket", root.sock,
            "--sleep-after", String(root.sleepAfter), "--speed", String(root.speed)].concat(viewArgs)
            .concat(root.shouldPlay ? [] : ["--paused"]).concat([root.playable])
        engineProc.running = true
    }

    Process {
        id: engineProc
        property string file: ""
        stderr: StdioCollector { id: engineErr }
        onRunningChanged: {
            if (engineProc.running) {
                root.engineState = root.shouldPlay ? "playing" : "paused"
                connector.tries = 0
                connector.restart()
            } else {
                sockConn.connected = false
                stopper.stop()
                root.stopping = false
                root.engineState = "off"
                Qt.callLater(root.sync)
            }
        }
        onExited: code => {
            if (code !== 0 && code !== 143 && code !== 15) {
                root.failedFor = engineProc.file
                const msg = engineErr.text.trim().split("\n").pop()
                root.errorText = code === 3 ? "This video can't play on the GPU" : (msg || "The video engine stopped")
                console.warn("[ServiceVideoWall] engine exited", code, engineErr.text.trim())
            }
        }
    }

    Timer {
        id: connector
        property int tries: 0
        interval: 60
        repeat: true
        onTriggered: {
            if (!engineProc.running || sockConn.connected || ++connector.tries > 50) {
                connector.stop()
                return
            }
            sockConn.connected = true
        }
    }

    Socket {
        id: sockConn
        path: root.sock
        onConnectedChanged: {
            if (!sockConn.connected)
                return
            connector.stop()
            sockConn.write("status\n")
            for (const name in root.views)
                sockConn.write("view " + name + " " + root.views[name] + "\n")
            sockConn.write((root.shouldPlay ? "play" : "pause") + "\n")
        }
        parser: SplitParser {
            onRead: line => root.onLine(line)
        }
    }

    function send(cmd) {
        if (sockConn.connected)
            sockConn.write(cmd + "\n")
    }

    function onLine(line) {
        const sp = line.indexOf(" ")
        const word = sp < 0 ? line : line.slice(0, sp)
        const rest = sp < 0 ? "" : line.slice(sp + 1)
        if (word === "state")
            root.engineState = rest
        else if (word === "ready")
            root.firstFrame()
        else if (word === "error")
            root.errorText = rest
        else if (word === "snapped" && root.handing && rest === root.pendingSnap)
            root.snapshot = rest
        else if (word === "snapfail" && root.handing)
            root.stopEngine()
        else if (word === "faded" && root.stopping)
            root.killEngine()
    }

    function setEnabled(on) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, { videoWallpaper: on })
    }

    function togglePlay() {
        if (!root.enabled) {
            root.userPaused = false
            root.setEnabled(true)
            return
        }
        root.userPaused = root.playing
        if (!root.userPaused && !root.shouldPlay)
            root.send("play")
    }

    IpcHandler {
        target: "videowall"
        function toggle(): void { root.togglePlay() }
        function play(): void {
            root.userPaused = false
            if (!root.enabled)
                root.setEnabled(true)
        }
        function pause(): void { root.userPaused = true }
        function still(): void { root.setEnabled(!root.enabled) }
        function status(): string {
            return JSON.stringify({ state: root.engineState, source: root.source, playing: root.playable,
                reason: root.pauseReason, error: root.errorText })
        }
    }
}
