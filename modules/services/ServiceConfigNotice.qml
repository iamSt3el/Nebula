pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    readonly property bool ready: true
    readonly property bool iconReady: SettingsAppIcon.ready
    property var held: []

    onIconReadyChanged: if (root.iconReady) root.release()
    readonly property string runFile: Paths.stateDir + "/last-run-commit"

    function send(title, body, timeout) {
        if (root.iconReady) {
            root.post(title, body, timeout)
            return
        }
        root.held = root.held.concat([[title, body, timeout]])
        heldCap.start()
    }

    function release() {
        heldCap.stop()
        const list = root.held
        root.held = []
        for (const n of list)
            root.post(n[0], n[1], n[2])
    }

    function post(title, body, timeout) {
        const cmd = ["notify-send", "--app-name=Nebula", "--app-icon=" + SettingsAppIcon.path, "--expire-time=" + timeout]
        Quickshell.execDetached(body !== "" ? cmd.concat([title, body]) : cmd.concat([title]))
    }

    function configLoaded() {
        const now = Date.now()
        if (now - memo.lastConfigAt < 4000)
            return
        memo.lastConfigAt = now
        root.send("Config loaded", "", 3000)
    }

    Timer {
        id: heldCap
        interval: 1500
        onTriggered: root.release()
    }

    PersistentProperties {
        id: memo
        reloadableId: "configNotice"
        property double lastConfigAt: 0
    }

    Connections {
        target: Quickshell
        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup()
            root.configLoaded()
        }
        function onReloadFailed(errorString) {
            Quickshell.inhibitReloadPopup()
            root.send("Config failed to load", errorString, 8000)
        }
    }

    Connections {
        target: SettingsConfig
        function onExternalLoaded() {
            root.configLoaded()
        }
    }

    Process {
        running: true
        command: ["sh", "-c", 'd="$1"; f="$2"\n'
            + 'head=$(git -C "$d" rev-parse --short HEAD 2>/dev/null) || exit 0\n'
            + 'up=$(git -C "$d" rev-parse --short "@{u}" 2>/dev/null)\n'
            + 'last=$(cat "$f" 2>/dev/null)\n'
            + 'mkdir -p "$(dirname "$f")" && printf "%s\\n" "$head" > "$f"\n'
            + '[ -n "$last" ] && [ "$last" != "$head" ] && [ "$head" = "$up" ] || exit 0\n'
            + 'ver=$(sed -n "s/^__version__ = \\"\\(.*\\)\\"/\\1/p" "$d/cli/nebula/__init__.py")\n'
            + 'printf "%s %s\\n" "$ver" "$head"',
            "sh", Quickshell.shellDir, root.runFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(" ")
                if (parts.length < 2)
                    return
                const ver = parts[0], head = parts[1]
                root.send("Nebula updated", ver !== "" ? "Now on " + ver + " (" + head + ")" : "Now on " + head, 6000)
            }
        }
    }
}
