pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    readonly property bool on: SettingsConfig.general.dashWindow ?? true
    readonly property string prefer: {
        const v = SettingsConfig.general.dashClock ?? "auto"
        return ["line", "left", "center", "right"].includes(v) ? v : "auto"
    }
    readonly property string source: WallpaperTheme.wallpaperScreen
    readonly property int floor: {
        const toggles = SettingsConfig.general.dashToggles ?? true
        const stats = SettingsConfig.general.dashStats ?? true
        const inner = (toggles ? 48 : 0) + (stats ? 18 : 0) + (toggles && stats ? 12 : 0)
        return inner > 0 ? 680 - 12 - 28 - inner : 668
    }
    readonly property string key: root.on && root.source !== "" ? Qt.md5(root.source + "|" + root.prefer + "|" + root.floor) : ""
    readonly property string file: root.key !== "" ? Paths.cache("dash-scene") + "/" + root.key + ".json" : ""

    property var _made: null
    readonly property bool ready: root._made !== null && root._made.source === root.source
    readonly property var plain: ({
        image: root.source, cut: "", cutBox: [0, 0, 0, 0], kind: "line", clock: [16, 44, 428, 150], gap: 14,
        light: true, lum: [2, 12, 40], back: "#202020", sliders: "sides", chip: [128, 444], chipAt: "bottom", plain: true
    })
    readonly property var plan: root.ready ? root._made : root.plain

    property string _lastSource: ""

    onKeyChanged: root._arm()
    Component.onCompleted: root._arm()

    function _arm() {
        if (root.key === "")
            return
        settle.interval = root._lastSource === root.source ? 120 : 700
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
        maker.command = ["nice", "-n", "15", Paths.cli, "wallpaper", "scene", root.source, root.file,
            "--depth", Paths.cache("wallpaper-depth") + "/" + Qt.md5(root.source) + ".png", "--clock", root.prefer, "--floor", String(root.floor)]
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
                console.warn("[ServiceDashScene] " + makerErr.text.trim())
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
