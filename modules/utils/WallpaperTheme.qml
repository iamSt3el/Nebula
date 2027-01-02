pragma Singleton
import Quickshell
import QtQuick
import Quickshell.Io
import qs.modules.settings

Singleton {
    id: root

    // Defaults — used on startup until the JSON cache loads
    property string primary: "#ffb2b8"
    property string primaryText: "#67001d"
    property string primaryContainer: "#ff506d"
    property string primaryContainerText: "#000000"

    property string secondary: "#ffb2b8"
    property string secondaryText: "#67001d"
    property string secondaryContainer: "#8c1c32"
    property string secondaryContainerText: "#ffdcdd"

    property string tertiary: "#ffb68f"
    property string tertiaryText: "#542100"
    property string tertiaryContainer: "#e76d19"
    property string tertiaryContainerText: "#000000"

    property string error: "#ffb4ab"
    property string errorText: "#690005"
    property string errorContainer: "#93000a"
    property string errorContainerText: "#ffdad6"

    property string surface: "#1f0f10"
    property string surfaceText: "#fbdbdc"
    property string surfaceVariant: "#5c3f41"
    property string surfaceVariantText: "#e5bdbf"

    property string outline: "#ac888a"
    property string outlineVariant: "#5c3f41"
    property string shadow: "#000000"
    property string scrim: "#000000"

    property string inverseSurface: "#fbdbdc"
    property string inverseSurfaceText: "#3f2b2d"
    property string inversePrimary: "#be003c"

    property string primaryFixed: "#ffdadb"
    property string primaryFixedText: "#40000e"
    property string primaryFixedDim: "#ffb2b8"
    property string primaryFixedVariantText: "#92002c"
    property string tertiaryFixedDim: "#ffb68f"

    property string surfaceDim: "#1f0f10"
    property string surfaceBright: "#493435"
    property string surfaceContainerLowest: "#190a0b"
    property string surfaceContainerLow: "#281718"
    property string surfaceContainer: "#2d1b1c"
    property string surfaceContainerHigh: "#382526"
    property string surfaceContainerHighest: "#443031"

    property string wallpaper: Quickshell.shellDir + "/assets/wallpapers/nebula-default.jpg"

    // The file the user picked. Differs from `wallpaper` only for a video, where
    // `wallpaper` is its still frame — everything that re-applies or matches a
    // wallpaper by path must use this.
    property string sourceWallpaper: Quickshell.shellDir + "/assets/wallpapers/nebula-default.jpg"

    signal applied()

    property double _reloadRequestedAt: 0

    property string _scaled: ""
    property string _scaledFor: ""
    readonly property string wallpaperScreen: root._scaledFor === root.wallpaper ? root._scaled : ""
    readonly property string _cli: Quickshell.shellDir + "/bin/nebula"
    readonly property string _scaleDir: Paths.cache("wallpaper-screen")
    readonly property size _coverSize: {
        let w = 0, h = 0
        for (const s of Quickshell.screens) {
            w = Math.max(w, Math.ceil(s.width * s.devicePixelRatio))
            h = Math.max(h, Math.ceil(s.height * s.devicePixelRatio))
        }
        const over = (SettingsConfig.general.wallpaperGlide ?? true) && SettingsConfig.general.wallpaperFill !== "full" ? 1.25 : 1
        const room = root.cameraOn ? root.camHeadroom : 1
        return Qt.size(Math.ceil((w || 1920) * over * room), Math.ceil((h || 1080) * room))
    }

    readonly property real camHeadroom: 1.15

    readonly property bool cameraOn: SettingsConfig.general.wallpaperCamera ?? true
    readonly property string _depthDir: Paths.cache("wallpaper-depth")
    property string _depth: ""
    property string _depthFor: ""
    readonly property string depthMap: root._depthFor !== "" && root._depthFor === root.wallpaperScreen ? root._depth : ""
    readonly property string wallpaperDepth: root._videoSource ? "" : root.depthMap
    readonly property bool _lockDepth: !SettingsConfig.greeterMode && SettingsConfig.lockscreen?.layout === "pins"
    readonly property string wallpaperDepthFor: root.wallpaperDepth !== "" ? root._depthFor : ""

    readonly property bool _videoSource: root.sourceWallpaper !== "" && root.sourceWallpaper !== root.wallpaper
    onWallpaperScreenChanged: {
        if (depthProc.running && depthProc.target !== root.wallpaperScreen) {
            depthProc.pending = false
            depthProc.running = false
        }
        depthDelay.interval = Object.keys(GlobalStates.camFocus ?? {}).length > 0 ? 250 : 3000
        depthDelay.restart()
    }
    onCameraOnChanged: Qt.callLater(root._makeDepth)
    on_LockDepthChanged: Qt.callLater(root._makeDepth)

    Timer {
        id: depthDelay
        interval: 3000
        onTriggered: root._makeDepth()
    }
    function _makeDepth() {
        const src = root.wallpaperScreen
        if (src === "" || root._depthFor === src || !(root._lockDepth || (root.cameraOn && !root._videoSource)))
            return
        if (depthProc.running) {
            depthProc.pending = true
            return
        }
        depthProc.target = src
        depthProc.command = ["nice", "-n", "15", root._cli, "wallpaper", "depth", src,
            root._depthDir + "/" + Qt.md5(src) + ".png"]
        depthProc.running = true
    }

    Process {
        id: depthProc
        property string target: ""
        property bool pending: false
        stdout: StdioCollector { id: depthOut }
        onExited: code => {
            const out = depthOut.text.trim()
            if (code === 0 && out !== "") {
                root._depth = out
                root._depthFor = depthProc.target
            }
            if (depthProc.pending) {
                depthProc.pending = false
                Qt.callLater(root._makeDepth)
            }
        }
    }

    readonly property string _tone: KindleMode.wallpaper === "keep" ? "" : KindleMode.wallpaper === "eink" ? "eink" : "grey"

    onWallpaperChanged: Qt.callLater(root._rescale)
    on_CoverSizeChanged: Qt.callLater(root._rescale)
    on_ToneChanged: Qt.callLater(root._rescale)
    function _rescale() {
        if (root.wallpaper === "")
            return
        if (scaleProc.running) {
            scaleProc.pending = true
            scaleProc.running = false
            return
        }
        const w = root._coverSize.width, h = root._coverSize.height
        scaleProc.target = root.wallpaper
        scaleProc.command = [root._cli, "wallpaper", "screen", root.wallpaper,
            root._scaleDir + "/" + Qt.md5(root.wallpaper) + "-" + w + "x" + h + (root._tone ? "-" + root._tone : "") + ".jpg",
            String(w), String(h)].concat(root._tone ? ["--" + root._tone] : [])
        scaleProc.running = true
    }

    Process {
        id: scaleProc
        property string target: ""
        property bool pending: false
        stdout: StdioCollector { id: scaleOut }
        onExited: code => {
            const out = scaleOut.text.trim()
            if (scaleProc.target === root.wallpaper) {
                root._scaled = code === 0 && out !== "" ? out : root.wallpaper
                root._scaledFor = scaleProc.target
            }
            if (scaleProc.pending) {
                scaleProc.pending = false
                Qt.callLater(root._rescale)
            }
        }
    }

    property bool _primed: false
    readonly property bool primed: root._primed
    readonly property var _roles: ["primary", "primaryText", "primaryContainer", "primaryContainerText", "secondary", "secondaryText", "secondaryContainer", "secondaryContainerText", "tertiary", "tertiaryText", "tertiaryContainer", "tertiaryContainerText", "error", "errorText", "errorContainer", "errorContainerText", "surface", "surfaceText", "surfaceVariant", "surfaceVariantText", "outline", "outlineVariant", "shadow", "scrim", "inverseSurface", "inverseSurfaceText", "inversePrimary", "primaryFixed", "primaryFixedText", "primaryFixedDim", "primaryFixedVariantText", "tertiaryFixedDim", "surfaceDim", "surfaceBright", "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest"]

    readonly property var _fileNames: ({ primaryFixedVariantText: "onPrimaryFixedVariant", primaryFixedText: "onPrimaryFixed" })

    function _fromFile(c, k) {
        return c[root._fileNames[k] ?? k]
    }

    function _differs(c) {
        for (const k of root._roles) {
            const v = root._fromFile(c, k)
            if (v && !Qt.colorEqual(root[k], v))
                return true
        }
        return false
    }

    function _assign(c) {
        for (const k of root._roles) {
            const v = root._fromFile(c, k)
            if (v)
                root[k] = v
        }
        root.applied()
    }

    function _apply(json) {
        const elapsed = _reloadRequestedAt > 0
            ? (Date.now() - _reloadRequestedAt).toFixed(0) + "ms"
            : "startup"
        try {
            const c = JSON.parse(json)
            root._lastJson = json
            if (c.wallpaper)
                root.wallpaper = c.wallpaper
            root.sourceWallpaper = c.sourceWallpaper || c.wallpaper || root.sourceWallpaper
            if (root._primed && root._differs(c))
                Colors.beginShift()
            root._assign(c)
            root._primed = true
        } catch (e) {
            console.error("[WallpaperTheme] Failed to parse colors.json (" + elapsed + "):", e)
        }
        _reloadRequestedAt = 0
    }

    readonly property string _colorsPath: Paths.cache("colors.json")

    property string _held: ""
    readonly property bool _moving: GlobalStates.wallpaperMoves > 0
    on_MovingChanged: if (!root._moving) root._release()

    function _release() {
        heldCap.stop()
        if (root._held === "")
            return
        const json = root._held
        root._held = ""
        Qt.callLater(root._apply, json)
    }

    Timer {
        id: heldCap
        interval: 4000
        onTriggered: root._release()
    }

    function _take(json) {
        if (!root._moving) {
            root._held = ""
            root._apply(json)
            return
        }
        try {
            const c = JSON.parse(json)
            if (c.wallpaper && c.wallpaper !== root.wallpaper) {
                root._held = ""
                root._apply(json)
                return
            }
        } catch (e) {
        }
        root._held = json
        if (!heldCap.running)
            heldCap.start()
    }

    Component.onCompleted: {
        _forceReopen()
        Qt.callLater(root._rescale)
    }

    // reload() re-reads from the same open FD, which points to the OLD inode after
    // matugen's atomic rename (rename changes the inode, FD stays on deleted file).
    // Resetting path forces FileView to close the stale FD and re-open by path.
    function showNow(path) {
        if (!path || path === root.wallpaper)
            return
        root.wallpaper = path
        root.sourceWallpaper = path
    }

    property bool skipFile: false
    property string _lastJson: ""
    property var _memAlt: null

    function applyAlt(mode, fromMode, source, variant) {
        const prev = root._lastJson
        const m = root._memAlt
        let json = ""
        if (m && m.mode === mode && m.source === source && m.variant === variant) {
            json = m.json
        } else if (altFile.ready) {
            try {
                const f = JSON.parse(altFile.text()).altFor
                if (f && f.mode === mode && f.source === source && f.variant === variant)
                    json = altFile.text()
            } catch (e) {
            }
        }
        if (!json)
            return false
        root._memAlt = prev ? { json: prev, mode: fromMode, source: source, variant: variant } : null
        root._take(json)
        return true
    }

    FileView {
        id: altFile
        property bool ready: false
        path: Paths.cache("colors-alt.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: altFile.ready = true
        onLoadFailed: altFile.ready = false
    }

    function reloadColors() {
        _reloadRequestedAt = Date.now()
        _forceReopen()
    }

    function _forceReopen() {
        colorFile.path = ""
        colorFile.path = root._colorsPath
    }

    FileView {
        id: colorFile
        watchChanges: true
        onFileChanged: {
            // inotify IN_MOVED_TO fired — Qt already re-opened the FD here, so reload() is safe
            if (root._reloadRequestedAt === 0) root._reloadRequestedAt = Date.now()
            reload()
        }
        onLoaded: {
            if (root.skipFile)
                return
            const json = text()
            try {
                if (root._differs(JSON.parse(json)))
                    root._memAlt = null
            } catch (e) {
            }
            root._take(json)
        }
        onLoadFailed: console.warn("[WallpaperTheme] FileView could not load colors.json")
    }
}
