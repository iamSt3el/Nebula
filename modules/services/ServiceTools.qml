pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import qs.modules.settings


Singleton{
    id: root

    property var recorder: null
    readonly property bool recorderBuilt: Plugins.checked && Plugins.ready("recorder")
    readonly property bool isRecording: root.recorder?.recording ?? false
    readonly property string recordingMode: root.recorder?.mode ?? ""
    readonly property int recordingSeconds: root.recorder?.elapsed ?? 0
    readonly property string lastFilename: root.recorder?.filename ?? ""

    onRecorderBuiltChanged: root._linkRecorder()
    Component.onCompleted: root._linkRecorder()

    function _linkRecorder() {
        if (root.recorder || !root.recorderBuilt)
            return
        const c = Qt.createComponent("RecorderLink.qml")
        if (c.status === Component.Ready)
            root.recorder = c.createObject(root)
        else
            console.warn("[ServiceTools] screen recorder did not load:", c.errorString().trim())
    }

    function _askForRecorder() {
        ServiceNotification.sendNotification("Screen recording isn't ready yet",
            "Build it once in Settings, Recording", "Recording", "camera-video")
        GlobalStates.showSettings(6, "recording")
        GlobalStates.settingsOpen = true
    }

    property int  recordingBytes: 0
    property var  recordingMarks: []

    readonly property string recordingProfile: {
        const rec = SettingsConfig.recording
        var parts = [rec.codec === "libx264" ? "h264" : rec.codec, rec.framerate + " fps"]
        if (rec.audioEnabled) parts.push(root.audioSourceLabel)
        return parts.join(" · ")
    }

    readonly property string audioSourceLabel: {
        if (!SettingsConfig.recording.audioEnabled) return "no audio"
        const s = SettingsConfig.recording.audioSource ?? "mic"
        if (s === "system") return "system audio"
        if (s === "both")   return "mic + system"
        return "mic"
    }

    readonly property string audioMode: SettingsConfig.recording.audioEnabled
                                        ? (SettingsConfig.recording.audioSource ?? "mic") : "off"
    readonly property string audioIcon: root.audioMode === "mic" ? "mic"
                                      : root.audioMode === "system" ? "volume_up"
                                      : root.audioMode === "both" ? "graphic_eq" : "mic_off"
    readonly property string audioTip: root.audioMode === "mic" ? "Recording the mic"
                                     : root.audioMode === "system" ? "Recording desktop sound"
                                     : root.audioMode === "both" ? "Recording mic and desktop sound" : "Recording without sound"

    function cycleAudio() {
        const seq = ["off", "mic", "system", "both"]
        const next = seq[(seq.indexOf(root.audioMode) + 1) % seq.length]
        SettingsConfig.recording = Object.assign({}, SettingsConfig.recording,
            next === "off" ? { audioEnabled: false } : { audioEnabled: true, audioSource: next })
    }

    function cycleDelay() {
        const seq = [0, 3, 5, 10]
        root.captureDelay = seq[(seq.indexOf(root.captureDelay) + 1) % seq.length]
    }

    property var recordingRect: null

    function screenAt(rect) {
        if (!rect) return null
        const x = rect.x + rect.w / 2, y = rect.y + rect.h / 2
        return Quickshell.screens.find(s => x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) ?? null
    }

    function humanBytes(bytes) {
        const b = Number(bytes)
        if (!isFinite(b) || b <= 0) return ""
        if (b < 1024 * 1024) return (b / 1024).toFixed(0) + " KB"
        if (b < 1024 * 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MB"
        return (b / (1024 * 1024 * 1024)).toFixed(2) + " GB"
    }

    Timer {
        running: root.isRecording
        interval: 2000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.lastFilename === "") return
            sizeProc.command = ["stat", "-c", "%s", root.lastFilename]
            sizeProc.running = true
        }
    }

    Process {
        id: sizeProc
        stdout: SplitParser {
            onRead: line => {
                const n = parseInt(String(line).trim())
                if (!isNaN(n)) root.recordingBytes = n
            }
        }
    }

    function markMoment() {
        if (!root.isRecording || root.lastFilename === "") return
        const stamp = root.getFormattedRecordingTime()
        const next  = root.recordingMarks.slice()
        next.push(stamp)
        root.recordingMarks = next
        Quickshell.execDetached(["sh", "-c",
            "printf '%s\\n' " + root._shq(stamp) + " >> " + root._shq(root.lastFilename + ".marks.txt")])
    }

    onIsRecordingChanged: {
        if (root.isRecording) {
            root.recordingMarks = []
            root.recordingBytes = 0
        } else {
            root.recordingRect = null
        }
    }

    property string lastColor: ""

    Process {
        id: colorProc
        stdout: SplitParser {
            onRead: line => {
                const hex = String(line).trim()
                if (hex === "") return
                root.lastColor = hex
                ServiceNotification.sendNotification("Colour copied", hex, "Tools", "color-picker")
            }
        }
    }

    function pickColor() {
        if (colorProc.running) return
        colorProc.command = ["sh", "-c", "hyprpicker -a -f hex"]
        colorProc.running = true
    }

    // Send stop notification when recording finishes
    Connections {
        target: root.recorder
        function onFinished(duration) {
            const path = root.lastFilename
            const dur  = Math.floor(duration / 60) + ":" + String(duration % 60).padStart(2, "0")
            const safe = "'" + path.replace(/'/g, "'\\''") + "'"
            const dir  = "'" + path.replace(/'/g, "'\\''").replace(/\/[^/]*$/, "") + "'"
            Quickshell.execDetached(["sh", "-c",
                'A=$(notify-send "Recording Saved" "Duration: ' + dur + '" --app-icon=camera-video ' +
                '--action="open=Open" --action="folder=Show in Folder" --action="delete=Delete" --wait); ' +
                'case "$A" in ' +
                'open)   xdg-open ' + safe + ' ;; ' +
                'folder) xdg-open ' + dir  + ' ;; ' +
                'delete) rm -- '    + safe + ' ;; ' +
                'esac'
            ])
        }
        function onFailed(reason, kept) {
            ServiceNotification.sendNotification(
                kept ? "Recording ended early" : "Recording didn't work",
                (kept ? "What was recorded so far is saved. " : "") + (/^Assertion|^$/.test(reason) ? "The recorder stopped on its own" : reason),
                "Recording",
                "dialog-error"
            )
        }
    }

    // ── Screenshot sound ──────────────────────────────────────────────────────
    function playShutterSound() {
        const p = SettingsConfig.screenshot.soundPath || ""
        if (SettingsConfig.screenshot.soundEnabled && p !== "")
            Quickshell.execDetached(["paplay", Paths.expand(p)])
    }

    // Captures the path grimblast prints to stdout, then sends a notification with actions
    property string _screenshotPath: ""
    readonly property bool screenshotActive: GlobalStates.areaSelectOpen
        || root.countdownRemaining > 0
        || screenshotProc.running
        || areaScreenshotProc.running

    Process {
        id: screenshotProc
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim()
                if (p !== "") root._screenshotPath = p
            }
        }
        onExited: exitCode => {
            root.playShutterSound()
            if (exitCode === 0 && root._screenshotPath !== "")
                root.screenshotReady(root._screenshotPath)
            else
                root._sendScreenshotNotif(root._screenshotPath)
            root._screenshotPath = ""
        }
    }

    Process {
        id: areaScreenshotProc
        onExited: exitCode => {
            root.playShutterSound()
            if (exitCode === 0 && root._areaScreenshotPath !== "")
                root.screenshotReady(root._areaScreenshotPath)
            else
                root._sendScreenshotNotif(root._areaScreenshotPath)
        }
    }

    property int  captureDelay: 0
    readonly property bool freeze: SettingsConfig.screenshot?.freeze === true

    function setFreeze(on) {
        SettingsConfig.screenshot = Object.assign({}, SettingsConfig.screenshot, { freeze: on === true })
    }

    function freezeFramePath(name) {
        return "/tmp/quickshell-freeze-" + name.replace(/[^A-Za-z0-9_-]/g, "_") + "-" + Date.now() + ".png"
    }

    property var lastShotRect: null

    function _rectFromGeo(geo) {
        const m = /^(-?\d+),(-?\d+)\s+(\d+)x(\d+)/.exec(geo ?? "")
        return m ? { x: +m[1], y: +m[2], w: +m[3], h: +m[4] } : null
    }

    function _screenRect(name) {
        const s = Quickshell.screens.find(s => s.name === name)
        return s ? { x: s.x, y: s.y, w: s.width, h: s.height } : null
    }

    function ocrFile(path) {
        root._ocrText = ""
        ocrProc.command = ["tesseract", path, "-", "--psm", "3"]
        ocrProc.running = true
    }

    function frozenShot(frame, crop, rect) {
        root.lastShotRect = rect ?? null
        const out = root._newShotPath()
        const cut = crop !== "" ? " -crop " + crop + " +repage" : ""
        root._areaScreenshotPath = out.path
        areaScreenshotProc.command = ["sh", "-c",
            "mkdir -p " + root._shq(out.dir) + " && magick " + root._shq(frame) + cut + " " + root._shq(out.path)
            + " && wl-copy < " + root._shq(out.path) + "; rc=$?; rm -f " + root._shq(frame) + " /tmp/quickshell-freeze-*; exit $rc"]
        areaScreenshotProc.running = true
    }

    function frozenOcr(frame, crop) {
        root._ocrText = ""
        ocrProc.command = ["sh", "-c",
            "magick " + root._shq(frame) + " -crop " + crop + " +repage -resize 200% png:- | tesseract - - --dpi 300 --psm 6 2>/dev/null; rm -f "
            + root._shq(frame) + " /tmp/quickshell-freeze-*"]
        ocrProc.running = true
    }
    property int  countdownRemaining: 0
    readonly property bool countingDown: countdownRemaining > 0
    signal screenshotReady(string path)

    property string _pendingKind: ""
    property string _pendingGeo:  ""
    property bool   _pendingNow:  false
    readonly property var countdownRect: root._pendingKind === "Area" ? root._rectFromGeo(root._pendingGeo) : null
    readonly property var countdownScreen: {
        const g = root._pendingGeo
        if (root._pendingKind === "Screen")
            return Quickshell.screens.find(s => s.name === g) ?? null
        const m = /^(-?\d+),(-?\d+)/.exec(g)
        if (root._pendingKind === "Area" && m)
            return Quickshell.screens.find(s => +m[1] >= s.x && +m[1] < s.x + s.width
                                             && +m[2] >= s.y && +m[2] < s.y + s.height) ?? null
        return null
    }

    Timer {
        id: countdownTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdownRemaining -= 1
            if (root.countdownRemaining <= 0) {
                stop()
                root._runPendingCapture()
            }
        }
    }

    function _beginCapture(kind, geo, now) {
        root._pendingNow  = now === true && root.captureDelay <= 0
        root._pendingKind = kind
        root._pendingGeo  = geo
        if (root.captureDelay > 0) {
            root.countdownRemaining = root.captureDelay
            countdownTimer.restart()
        } else {
            root._runPendingCapture()
        }
    }

    function _runPendingCapture() {
        const k = root._pendingKind, g = root._pendingGeo
        const now = root._pendingNow
        root._pendingKind = ""
        root._pendingGeo  = ""
        if (k === "Screen")    root._doScreenshot(g, now)
        else if (k === "Area") root._doAreaScreenshot(g, now)
    }

    function cancelCountdown() {
        countdownTimer.stop()
        root.countdownRemaining = 0
        root._pendingKind = ""
        root._pendingGeo  = ""
    }

    function editScreenshot(path) {
        Quickshell.execDetached(["swappy", "-f", path])
    }

    function deleteScreenshot(path) {
        Quickshell.execDetached(["rm", "-f", path])
    }

    function copyScreenshot(path) {
        Quickshell.execDetached(["sh", "-c", "wl-copy < " + root._shq(path)])
    }

    property string _areaScreenshotPath: ""

    property string _ocrText: ""
    readonly property bool ocrBusy: ocrProc.running

    Process {
        id: ocrProc
        stdout: StdioCollector {
            onStreamFinished: root._ocrText = this.text
        }
        onExited: exitCode => {
            var t = (root._ocrText ?? "").trim()
            if (exitCode !== 0 || t.length === 0) {
                ServiceNotification.sendNotification(
                    "No text found", "Nothing recognisable in that region", "OCR", "edit-find")
                return
            }
            Quickshell.execDetached(["sh", "-c",
                "printf '%s' " + root._shq(t) + " | wl-copy"])
            var preview = t.length > 140 ? t.substring(0, 140) + "\u2026" : t
            ServiceNotification.sendNotification("Text copied", preview, "OCR", "edit-copy")
        }
    }

    function _shq(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'" }

    property var    ocrLines:   []
    property string ocrImage:   ""
    readonly property bool ocrScanning: ocrScanProc.running
    signal ocrCaptureReady(string path)
    signal ocrScanFinished(int count)

    function ocrFrameSaved(ok) {
        if (!ok) {
            root.ocrImage = ""
            GlobalStates.liveTextOpen = false
            ServiceNotification.sendNotification(
                "Live Text failed", "Could not capture the screen", "OCR", "dialog-error")
            return
        }
        root.ocrCaptureReady(root.ocrImage)
        ocrScanProc.command = ["sh", "-c",
            "tesseract " + root._shq(root.ocrImage) + " - tsv --psm 11 2>/dev/null"]
        ocrScanProc.running = true
    }

    Process {
        id: ocrScanProc
        stdout: StdioCollector {
            onStreamFinished: root._parseTsv(this.text)
        }
        onExited: exitCode => {
            if (exitCode !== 0) root.ocrLines = []
            root.ocrScanFinished(root.ocrLines.length)
        }
    }

    property string liveTextOutput: ""

    Timer {
        id: liveTextSettle
        onTriggered: GlobalStates.liveTextOpen = true
    }

    function startLiveText(outputName, delayMs) {
        if (GlobalStates.liveTextOpen || ocrScanProc.running || liveTextSettle.running) return
        root.ocrLines = []
        root.liveTextOutput = outputName
        root.ocrImage = "/tmp/quickshell-livetext-" + Date.now() + ".png"
        liveTextSettle.interval = Math.max(1, delayMs ?? 0)
        liveTextSettle.restart()
    }

    function clearScan() {
        if (root.ocrImage !== "")
            Quickshell.execDetached(["rm", "-f", root.ocrImage])
        root.ocrImage = ""
        root.ocrLines = []
    }

    property real ocrSplitRatio: 1.5

    function _parseTsv(tsv) {
        var rows = String(tsv).split("\n")
        var byLine = {}
        var order  = []

        for (var i = 1; i < rows.length; i++) {
            var f = rows[i].split("\t")
            if (f.length < 12) continue

            var level = parseInt(f[0])
            if (level !== 4 && level !== 5) continue

            var key = f[2] + "/" + f[3] + "/" + f[4]
            if (byLine[key] === undefined) {
                byLine[key] = { h: 0, words: [] }
                order.push(key)
            }

            if (level === 4) {
                byLine[key].h = parseInt(f[9])
            } else if (parseFloat(f[10]) >= 40) {
                var word = f[11]
                if (word === undefined || word.trim() === "") continue
                byLine[key].words.push({
                    x: parseInt(f[6]), y: parseInt(f[7]),
                    w: parseInt(f[8]), h: parseInt(f[9]),
                    t: word
                })
            }
        }

        var out = []
        for (var j = 0; j < order.length; j++) {
            var e = byLine[order[j]]
            if (e.words.length === 0) continue

            var ws = e.words.slice().sort(function(a, b) { return a.x - b.x })
            var ref = e.h > 0 ? e.h : ws[0].h
            var limit = Math.max(ref, 1) * root.ocrSplitRatio

            var segs = [[ws[0]]]
            for (var k = 1; k < ws.length; k++) {
                var prev = ws[k - 1]
                if (ws[k].x - (prev.x + prev.w) > limit) segs.push([ws[k]])
                else segs[segs.length - 1].push(ws[k])
            }

            for (var m = 0; m < segs.length; m++) {
                var seg = segs[m]
                var x0 = seg[0].x, y0 = seg[0].y, x1 = seg[0].x + seg[0].w, y1 = seg[0].y + seg[0].h
                var parts = []
                for (var n = 0; n < seg.length; n++) {
                    var t = seg[n]
                    if (t.x < x0) x0 = t.x
                    if (t.y < y0) y0 = t.y
                    if (t.x + t.w > x1) x1 = t.x + t.w
                    if (t.y + t.h > y1) y1 = t.y + t.h
                    parts.push(t.t)
                }
                if (x1 - x0 < 6 || y1 - y0 < 6) continue
                out.push({ x: x0, y: y0, w: x1 - x0, h: y1 - y0, text: parts.join(" ") })
            }
        }
        root.ocrLines = out
    }

    function copyText(t) {
        var s = String(t).trim()
        if (s === "") return
        Quickshell.execDetached(["sh", "-c", "printf '%s' " + root._shq(s) + " | wl-copy"])
        var preview = s.length > 140 ? s.substring(0, 140) + "\u2026" : s
        ServiceNotification.sendNotification("Text copied", preview, "OCR", "edit-copy")
    }

    // Grab a region, run it through tesseract, put the text on the clipboard.
    // --psm 6 assumes a uniform block, which suits UI text far better than the
    // default page-segmentation mode. Capturing at 2x and telling tesseract the
    // DPI doubled measurably improves accuracy on small antialiased UI text.
    function ocrArea(geo) {
        root._ocrText = ""
        ocrProc.command = ["sh", "-c",
            "grim -s 2 -g " + root._shq(geo) + " - | tesseract - - --dpi 300 --psm 6 2>/dev/null"]
        ocrProc.running = true
    }

    function _sendScreenshotNotif(path) {
        if (path === "") return
        const safe = "'" + path.replace(/'/g, "'\\''") + "'"
        const dir  = "'" + path.replace(/'/g, "'\\''").replace(/\/[^/]*$/, "") + "'"
        Quickshell.execDetached(["sh", "-c",
            'A=$(notify-send "Screenshot" ' + safe + ' --app-icon=camera-photo ' +
            '--action="open=Open" --action="folder=Show in Folder" --action="delete=Delete" --wait); ' +
            'case "$A" in ' +
            'open)   xdg-open ' + safe + ' ;; ' +
            'folder) xdg-open ' + dir  + ' ;; ' +
            'delete) rm -- '    + safe + ' ;; ' +
            'esac'
        ])
    }

    property var tools: [
        {
            name: "Record",
            icon: "screen_record",
            options:[
                {
                    name: "Screen",
                    icon: "screenshot_frame_2",
                    audio: false
                },

                {
                    name: "Window",
                    icon: "window",
                    audio: false
                },
                {
                    name: "Area",
                    icon: "select",
                    audio: false
                },
 
            ]
        },
        {
            name: "Screenshot",
            icon: "photo_camera",
            options:[
                {
                    name: "Screen",
                    icon: "screenshot_frame_2",
                    command: ["sh", "-c", "sleep 0.5 && grimblast copysave output"]

                },
                {
                    name: "Window",
                    icon: "window",
                    command: ["sh", "-c", "sleep 0.5 && grimblast copysave active"]

                },
                {
                    name: "Area",
                    icon: "select",
                    command: ["sh", "-c", "sleep 0.5 && grimblast copysave area"]

                }
            ]
        },
        {
            name: "Setting",
            icon: "settings"
        },
        {
            name: "Power",
            icon: "power_settings_new",
            options:[
                {
                    name: "Shutdown",
                    icon: "power_settings_new",
                    command: ["systemctl", "poweroff"]


                },
                {
                    name: "Restart",
                    icon: "refresh",
                    command: ["systemctl", "reboot"]

                },
                {
                    name: "Logout",
                    icon: "logout",
                    command: ["loginctl", "lock-session"]

                }
            ]
        }
    ]

    // Delay timer for Area mode: fires after the widget fully closes so
    // HyprlandFocusGrab is released before slurp requests Wayland input.
    Timer {
        id: delayTimer
        interval: 700
        repeat: false
        property string pendingMode: ""
        property string pendingGeometry: ""
        onTriggered: root.toggleRecording(pendingMode, pendingGeometry)
    }

    // Call this from ToolsWidgetContent for Area/Window so the timer
    // survives the Loader teardown.
    function startDelayed(mode, geometry) {
        delayTimer.pendingMode = mode
        delayTimer.pendingGeometry = geometry
        delayTimer.restart()
    }

    // Generate filename using SettingsConfig output path + muxer extension
    function generateFilename() {
        var now = new Date()
        var timestamp = now.getFullYear() + "-" +
            String(now.getMonth() + 1).padStart(2, "0") + "-" +
            String(now.getDate()).padStart(2, "0") + "_" +
            String(now.getHours()).padStart(2, "0") + "." +
            String(now.getMinutes()).padStart(2, "0") + "." +
            String(now.getSeconds()).padStart(2, "0")
        var dir = Paths.expand(SettingsConfig.recording.outputPath)
        var ext = SettingsConfig.recording.muxer
        return dir + "/recording_" + timestamp + "." + ext
    }

    function toggleRecording(mode, geometry) {
        if (root.isRecording) {
            root.stopRecording()
            return
        }

        root.recordingRect = null
        if (mode === "Screen")
            root._startRecording(mode, "-o " + root._shq(geometry || Hyprland.focusedMonitor.name))
        else if (mode === "Area")
            // slurp must run after the tools widget fully closes and releases its focus grab
            root._startRecording(mode, `-g "$(slurp)"`)
    }

    function _recordCommand(target, filename) {
        const rec = SettingsConfig.recording
        const q = v => root._shq(v)
        const dir = Paths.expand(rec.outputPath)
        const sink = Pipewire.defaultAudioSink?.name ?? ""
        const source = Pipewire.defaultAudioSource?.name ?? ""
        const monitorRef = sink !== "" ? q(sink + ".monitor") : `"$(pactl get-default-sink).monitor"`
        const sourceRef = source !== "" ? q(source) : `"$(pactl get-default-source)"`
        const silent = `wf-recorder --codec ${q(rec.codec)} --pixel-format ${q(rec.pixelFormat)} -r ${q(rec.framerate)} ${target} -f ${q(filename)}`
        const open = `mkdir -p ${q(dir)} || exit 1; `
        if (!rec.audioEnabled)
            return open + silent
        const flags = ` --audio-codec ${q(rec.audioCodec)} --audio-bitrate ${q(rec.audioBitrate)} --sample-rate ${q(rec.audioSampleRate)}`
        const system = silent + ` --audio=${monitorRef}` + flags
        const mixed = `NULL_MOD=$(pactl load-module module-null-sink sink_name=qsrec_combined sink_properties=device.description=QuickshellCombined) && ` +
            `SYS_MOD=$(pactl load-module module-loopback source=${monitorRef} sink=qsrec_combined latency_msec=1) && ` +
            `MIC_MOD=$(pactl load-module module-loopback source=${sourceRef} sink=qsrec_combined latency_msec=1) && ` +
            silent + ` --audio=qsrec_combined.monitor` + flags +
            ` ; pactl unload-module $MIC_MOD ; pactl unload-module $SYS_MOD ; pactl unload-module $NULL_MOD`
        const server = `pactl info >/dev/null 2>&1 || { systemctl --user start pipewire-pulse.socket; i=0; ` +
            `until pactl info >/dev/null 2>&1 || [ $i -ge 15 ]; do sleep 0.1; i=$((i+1)); done; }; `
        const hasSink = `pactl list short sinks 2>/dev/null | grep -q .`
        const hasMic = `pactl list short sources 2>/dev/null | grep -qv '\\.monitor'`
        const mute = `notify-send -a Recording -i audio-volume-muted 'Recording without sound' ` +
            q(rec.audioSource === "system" ? "Nothing on this computer is playing sound out" : "No microphone was found") + `; ` + silent
        if (rec.audioSource === "system")
            return open + server + `if ${hasSink}; then ${system}; else ${mute}; fi`
        if (rec.audioSource === "both")
            return open + server + `if ${hasSink} && ${hasMic}; then ${mixed}; elif ${hasSink}; then ${system}; else ${mute}; fi`
        return open + server + `if ${hasMic}; then ${silent} --audio${flags}; else ${mute}; fi`
    }

    function _startRecording(mode, target) {
        if (!root.recorder) {
            root._askForRecorder()
            return
        }
        const filename = root.generateFilename()
        root.recorder.start(root._recordCommand(target, filename), mode, filename)
        ServiceNotification.sendNotification("Recording Started", "Recording " + mode, "Recording", "camera-video")
    }

    function stopRecording() {
        root.recorder?.stop()
    }

    function takeScreenshot(mode, output, now) {
        if (mode === "Screen") root._beginCapture("Screen", output ?? "", now)
    }

    function _doScreenshot(output, now) {
        root.lastShotRect = output ? root._screenRect(output) : null
        if (output) {
            root._grimToFile("-o " + root._shq(output), now)
            return
        }
        screenshotProc.command = ["sh", "-c", "sleep 0.5 && grimblast copysave output"]
        screenshotProc.running = true
    }

    // Called after the in-shell area selector provides a geometry string "x,y WxH"
    function takeAreaScreenshot(geo, now) {
        root._beginCapture("Area", geo, now)
    }

    function _doAreaScreenshot(geo, now) {
        root.lastShotRect = root._rectFromGeo(geo)
        root._grimToFile("-g " + root._shq(geo), now)
    }

    function _newShotPath() {
        var now = new Date()
        var ts  = now.getFullYear() + "-" +
                  String(now.getMonth() + 1).padStart(2, "0") + "-" +
                  String(now.getDate()).padStart(2, "0") + "_" +
                  String(now.getHours()).padStart(2, "0") + "." +
                  String(now.getMinutes()).padStart(2, "0") + "." +
                  String(now.getSeconds()).padStart(2, "0")
        var dir  = Paths.expand(SettingsConfig.screenshot.outputPath)
        return { dir: dir, path: dir + "/screenshot_" + ts + ".png" }
    }

    function _grimToFile(grimArgs, now) {
        var out  = root._newShotPath()
        var dir  = out.dir
        var path = out.path
        root._areaScreenshotPath = path
        areaScreenshotProc.command = ["sh", "-c",
            "mkdir -p " + root._shq(dir) + (now ? "" : " && sleep 0.4") + " && grim " + grimArgs + " " + root._shq(path) + " && wl-copy < " + root._shq(path)]
        areaScreenshotProc.running = true
    }

    // Start recording with a geometry string provided by the in-shell area selector
    function startWithGeometry(mode, geometry) {
        root.recordingRect = root._rectFromGeo(geometry)
        root._startRecording(mode, "-g " + root._shq(geometry))
    }

    function getFormattedRecordingTime() {
        const s = root.recordingSeconds
        return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
    }
}
