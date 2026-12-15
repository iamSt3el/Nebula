pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config") + "/nebula"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/nebula"
    readonly property string cacheDir: root.home + "/.cache/quickshell"
    readonly property string hyprDir: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config") + "/hypr"
    readonly property string cli: Quickshell.shellDir + "/bin/nebula"

    function cache(name) {
        return root.cacheDir + "/" + name
    }

    function expand(path) {
        const s = String(path ?? "")
        return s === "~" || s.startsWith("~/") ? root.home + s.slice(1) : s
    }

    function fromUrl(url) {
        const s = String(url ?? "")
        if (!s.startsWith("file://"))
            return s
        try {
            return decodeURIComponent(s.slice(7))
        } catch (e) {
            return s.slice(7)
        }
    }

    function shq(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }
}
