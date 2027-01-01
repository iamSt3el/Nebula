pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/plugins"
    readonly property var folders: ({ motion: "WindowMotion", video: "VideoWall", recorder: "ScreenRecorder" })

    property var states: ({})
    property bool checked: false
    property string building: ""
    property int elapsed: 0
    property var errors: ({})
    property var needs: ({})
    signal built(string id)

    function state(id) {
        return root.states[id] ?? "ready"
    }

    function ready(id) {
        return root.state(id) === "ready"
    }

    function check() {
        if (!checker.running)
            checker.running = true
    }

    function markOld(id) {
        root.states = Object.assign({}, root.states, { [id]: "old" })
    }

    function build(id) {
        if (root.building !== "" || !root.folders[id])
            return
        root.errors = Object.assign({}, root.errors, { [id]: "" })
        root.needs = Object.assign({}, root.needs, { [id]: "" })
        builder.tail = []
        root.elapsed = 0
        root.building = id
        builder.command = ["sh", "-c", "exec nice -n 10 bash \"$1\" 2>&1", "sh", root.dir + "/" + root.folders[id] + "/build.sh"]
        builder.running = true
    }

    Component.onCompleted: if (!SettingsConfig.greeterMode) root.check()

    Process {
        id: checker
        command: ["sh", root.dir + "/state.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) {
                    const w = line.trim().split(" ")
                    if (w.length === 2)
                        out[w[0]] = w[1]
                }
                root.states = out
                root.checked = true
                const id = builder.finished
                builder.finished = ""
                if (id !== "")
                    root.built(id)
            }
        }
    }

    Process {
        id: builder
        property var tail: []
        property string finished: ""
        stdout: SplitParser {
            onRead: line => {
                const t = line.trim()
                if (t !== "")
                    builder.tail = builder.tail.slice(-39).concat([t])
            }
        }
        onExited: code => {
            const id = root.building
            root.building = ""
            if (code === 0) {
                builder.finished = id
                root.check()
                return
            }
            const want = builder.tail.find(l => l.startsWith("NEEDS "))
            if (want)
                root.needs = Object.assign({}, root.needs, { [id]: want.slice(6) })
            const bad = builder.tail.find(l => /\berror\b/i.test(l)) ?? builder.tail[builder.tail.length - 1] ?? ""
            root.errors = Object.assign({}, root.errors, { [id]: want ? "needs" : bad !== "" ? bad : "The build stopped with code " + code })
            console.warn("[Plugins] " + id + " build failed (" + code + "): " + builder.tail.slice(-6).join(" | "))
        }
    }

    Timer {
        running: root.building !== ""
        interval: 1000
        repeat: true
        onTriggered: root.elapsed++
    }
}
