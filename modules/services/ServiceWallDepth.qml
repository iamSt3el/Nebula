pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    readonly property var w: SettingsConfig.widgets
    readonly property bool on: !SettingsConfig.greeterMode && (root.w.clockBehind ?? true) && (root.w.showWidgets ?? true)
        && ((root.w.showClock ?? false) || (root.w.showAnalogClock ?? false)) && KindleMode.wallpaper !== "blank"
    readonly property string source: WallpaperTheme.wallpaperScreen
    readonly property string video: ServiceVideoWall.wanted ? ServiceVideoWall.source : ""
    readonly property string key: root.on && root.source !== "" ? Qt.md5(root.source + "|" + root.video) : ""
    readonly property string file: root.key !== "" ? Paths.cache("wall-layers") + "/" + root.key + ".json" : ""

    property var _made: null
    readonly property var scene: root.key !== "" && root._made !== null && root._made.source === root.source
        && root._made.version === 2 ? root._made : null

    onKeyChanged: root._arm()
    Component.onCompleted: root._arm()

    function _arm() {
        settle.interval = 5000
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
        if (root.key === "" || root.scene !== null)
            return
        if (maker.running) {
            maker.pending = true
            if (maker.key !== root.key)
                maker.running = false
            return
        }
        maker.key = root.key
        maker.command = ["nice", "-n", "15", Paths.cli, "wallpaper", "layers", root.source, root.file]
            .concat(root.video !== "" ? ["--video", root.video] : [])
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
                console.warn("[ServiceWallDepth] " + makerErr.text.trim())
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

    function covered(layer, grid, a, view) {
        const gw = grid[0], gh = grid[1]
        const x0 = (view.x + a[0] * view.z) * gw, x1 = (view.x + a[2] * view.z) * gw
        const y0 = (view.y + a[1] * view.w) * gh, y1 = (view.y + a[3] * view.w) * gh
        let cover = 0, rim = 0, loose = 0
        for (let r = Math.max(0, Math.floor(y0)); r < Math.min(gh, y1); r++) {
            for (let c = Math.max(0, Math.floor(x0)); c < Math.min(gw, x1); c++) {
                const i = r * gw + c
                cover += Math.max(0, Math.min(c + 1, x1) - Math.max(c, x0)) * Math.max(0, Math.min(r + 1, y1) - Math.max(r, y0)) * layer.cover[i]
                rim += layer.rim[i]
                loose += layer.loose[i]
            }
        }
        return { cover: cover / 100 / Math.max(1e-6, (x1 - x0) * (y1 - y0)), rim: rim, loose: loose }
    }

    function weigh(layer, grid, spots, view) {
        let sum = 0, over = 0, rim = 0, loose = 0
        for (const a of spots) {
            const g = root.covered(layer, grid, a, view)
            sum += g.cover
            over = Math.max(over, g.cover - a[4])
            rim += g.rim
            loose += g.loose
        }
        return { cover: sum / spots.length, over: over, crisp: rim > 0 ? 1 - loose / rim : layer.crisp }
    }

    function pick(spots, around, view, was) {
        const s = root.scene
        const out = { layer: -1, keep: false, depth: 0.1, near: false }
        if (!s || s.layers.length === 0 || spots.length === 0)
            return out
        let best = -1e9
        for (let i = 0; i < s.layers.length; i++) {
            const l = s.layers[i]
            const g = root.weigh(l, s.grid, spots, view)
            out.near = out.near || root.covered(l, s.grid, around, view).cover > 0.0005
            if (g.over > 0 || (g.cover > 0.01 && g.crisp < 0.3))
                continue
            const v = 0.6 * g.crisp + 0.7 * Math.min(1, g.cover / 0.06) - 0.8 * Math.max(0, g.cover - 0.3) + (i === was ? 0.08 : 0)
            if (v > best) {
                best = v
                out.layer = i
                out.keep = true
                out.depth = l.cut * 0.6
            }
        }
        if (!out.keep)
            out.depth = 0.8
        return out
    }
}
