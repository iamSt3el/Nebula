pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.modules.settings

Singleton {
    id: root

    property bool available: false
    property int phase: 0
    property string action: ""
    property var walls: ({})
    property var blocks: ({})
    property int held: 0
    readonly property bool busy: root.phase > 0
    readonly property bool enabled: SettingsConfig.general?.shutdownAnimation ?? true
    readonly property int playMs: 2600

    readonly property var commands: ({
        restart: ["systemctl", "reboot"],
        shutdown: ["systemctl", "poweroff"],
        firmware: ["systemctl", "reboot", "--firmware-setup"]
    })

    signal collect()

    function execute(action, watched) {
        if (action === "logout")
            Hyprland.dispatch("hl.dsp.exit()")
        else if (root.commands[action] && watched) {
            powerCmd.command = root.commands[action]
            powerCmd.running = true
            authWait.restart()
        } else if (root.commands[action])
            Quickshell.execDetached(root.commands[action])
    }

    function abort() {
        failsafe.stop()
        authWait.stop()
        root.phase = 0
        root.walls = ({})
        root.blocks = ({})
    }

    Process {
        id: powerCmd
        onExited: code => {
            authWait.stop()
            if (code !== 0 && root.phase === 4)
                root.abort()
        }
    }

    Timer {
        id: authWait
        interval: 2500
        onTriggered: if (powerCmd.running && root.phase === 4) root.abort()
    }

    function run(action) {
        if (root.phase !== 0 || ServiceArrival.playing) {
            const realRunning = root.phase > 0 && root.action !== "preview"
            if (action !== "preview" && !realRunning)
                root.execute(action)
            return
        }
        if (!root.available || !root.enabled) {
            root.execute(action)
            return
        }
        root.action = action
        root.walls = ({})
        root.blocks = ({})
        root.held = 0
        root.phase = 1
        Hyprland.refreshToplevels()
        settle.restart()
    }

    function setWall(name, grab) {
        const w = Object.assign({}, root.walls)
        w[name] = grab
        root.walls = w
    }

    function setBlocks(name, list) {
        const b = Object.assign({}, root.blocks)
        b[name] = list
        root.blocks = b
    }

    function frameHeld() {
        root.held++
        if (root.held >= Quickshell.screens.length && root.phase === 2) {
            captureFallback.stop()
            startTimer.restart()
        }
    }

    Timer {
        id: settle
        interval: 520
        onTriggered: {
            root.collect()
            root.phase = 2
            captureFallback.restart()
        }
    }

    Timer {
        id: captureFallback
        interval: 700
        onTriggered: if (root.phase === 2) startTimer.restart()
    }

    Timer {
        id: startTimer
        interval: 70
        onTriggered: if (root.phase === 2) {
            root.phase = 3
            playTimer.restart()
        }
    }

    Timer {
        id: playTimer
        interval: root.playMs + 120
        onTriggered: {
            root.phase = 4
            if (root.action === "preview") {
                failsafe.interval = 700
            } else {
                failsafe.interval = 20000
                root.execute(root.action, true)
            }
            failsafe.restart()
        }
    }

    Timer {
        id: failsafe
        interval: 20000
        onTriggered: root.abort()
    }
}
