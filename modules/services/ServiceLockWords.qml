pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    property int viewers: 0
    readonly property bool chosen: SettingsConfig.lockscreen?.layout === "words"
    readonly property bool on: !SettingsConfig.greeterMode && (root.chosen || root.viewers > 0)
    readonly property string source: WallpaperTheme.wallpaperScreen
    readonly property string size: {
        const all = Quickshell.screens
        const want = SettingsConfig.general.primaryMonitor ?? ""
        const s = all.find(x => x.name === want) ?? all[0]
        return s ? Math.round(s.width * s.devicePixelRatio) + "x" + Math.round(s.height * s.devicePixelRatio) : ""
    }
    readonly property string key: root.on && root.source !== "" && root.size !== "" ? Qt.md5(root.source + "|" + root.size) : ""
    readonly property string file: root.key !== "" ? Paths.cache("lock-words") + "/" + root.key + ".json" : ""

    property var _made: null
    readonly property var scene: root._made !== null && root._made.source === root.source ? root._made : null

    property string _lastSource: ""

    onKeyChanged: root._arm()
    Component.onCompleted: root._arm()

    function _arm() {
        if (root.key === "")
            return
        settle.interval = root._lastSource === "" || root._lastSource === root.source ? 400 : 4000
        root._lastSource = root.source
        settle.restart()
    }

    Timer {
        id: settle
        onTriggered: {
            if (GlobalStates.wallpaperMoves > 0) {
                settle.interval = 400
                settle.restart()
            } else {
                root._make()
            }
        }
    }

    function _make() {
        if (root.key === "")
            return
        if (maker.running) {
            maker.pending = true
            if (maker.key !== root.key)
                maker.running = false
            return
        }
        maker.key = root.key
        maker.command = ["nice", "-n", "15", Paths.cli, "wallpaper", "words", root.source, root.file,
            "--depth", Paths.cache("wallpaper-depth") + "/" + Qt.md5(root.source) + ".png", "--size", root.size]
            .concat(KindleMode.wallpaper === "keep" && WallpaperTheme.wallpaper !== "" ? ["--full", WallpaperTheme.wallpaper] : [])
        maker.running = true
    }

    Process {
        id: maker
        property string key: ""
        property bool pending: false
        stdout: SplitParser {
            onRead: {
                if (maker.key === root.key)
                    planFile.reload()
            }
        }
        stderr: StdioCollector { id: makerErr }
        onExited: code => {
            if (code !== 0 && !maker.pending)
                console.warn("[ServiceLockWords] " + makerErr.text.trim())
            if (maker.pending) {
                maker.pending = false
                Qt.callLater(root._make)
            }
        }
    }

    FileView {
        id: planFile
        path: root.file
        printErrors: false
        onLoaded: {
            try {
                root._made = JSON.parse(planFile.text())
            } catch (e) {
                root._made = null
            }
        }
    }
}
