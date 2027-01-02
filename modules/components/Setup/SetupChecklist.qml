import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupRunner runner
    property bool load: false
    property bool read: false
    property var needs: []
    property var entries: []
    property bool follow: true

    readonly property bool begun: root.runner.started
    readonly property var rows: root.begun ? root.entries.filter(e => !e.choice) : root.entries
    readonly property var lacking: root.needs.filter(n => n.stage === "warn" || n.stage === "no")
    readonly property string have: {
        const list = root.needs.filter(n => n.stage === "ok").map(n => n.label.replace(/^(Disk|Internet)/, w => w.toLowerCase()))
        return list.length > 1 ? list.slice(0, -1).join(", ") + " and " + list[list.length - 1] : list.join("")
    }
    readonly property int nowAt: {
        const rev = root.runner.seenRev
        const states = root.runner.states
        const touched = root.runner.lastSeen
        let first = -1
        for (let i = 0; i < root.rows.length; i++) {
            const e = root.rows[i]
            if (e.kind === "heading" || states[e.step] !== "running" || (e.names && root.count(e.names, root.runner.placed) === e.names.length))
                continue
            if (e.names && e.names.indexOf(touched) >= 0)
                return i
            if (first < 0)
                first = i
        }
        return first
    }
    readonly property string nowStep: root.nowAt >= 0 ? root.rows[root.nowAt].step : ""

    function count(names, seen) {
        let n = 0
        for (const name of names)
            if (seen[name])
                n += 1
        return n
    }

    function stageOf(entry, at, states, rev, now) {
        if (entry.names && entry.names.length === 0)
            return "here"
        if (!root.begun)
            return "plan"
        if (entry.names && root.count(entry.names, root.runner.placed) === entry.names.length)
            return "done"
        const state = states[entry.step] ?? ""
        if (state === "done")
            return entry.names ? "missed" : "done"
        if (state === "failed")
            return "failed"
        return at === now ? "now" : "wait"
    }

    function noteOf(entry, stage, states, rev) {
        if (!entry.names)
            return ""
        const all = entry.names.length
        if (stage === "here")
            return "Already here"
        if (stage === "plan")
            return all === 1 ? "1 package" : all + " packages"
        const placed = root.count(entry.names, root.runner.placed)
        if (stage === "missed")
            return (all - placed) + " not installed"
        if (stage === "done" || states[entry.step] !== "running")
            return ""
        if (placed > 0)
            return placed + " of " + all
        const got = root.count(entry.names, root.runner.fetched)
        return got === all ? "Downloaded" : got > 0 ? "Downloading" : ""
    }

    function namesOf(entry, stage) {
        if (!entry.names)
            return ""
        return (stage === "missed" ? entry.names.filter(n => !root.runner.placed[n]) : entry.names).join(", ")
    }

    function parse(text) {
        const needs = []
        const entries = []
        let choice = false
        for (const raw of text.split("\n")) {
            const f = raw.split("\t")
            if (f[0] === "@@need") {
                needs.push({ stage: f[1], label: f[2], detail: f[3] ?? "" })
            } else if (f[0] === "@@section") {
                choice = f[1] === "You choose while it works"
                entries.push({ kind: "heading", label: f[1], step: "", choice: choice })
            } else if (f[0] === "@@pkgs") {
                entries.push({ kind: "packages", step: "packages", icon: f[1], label: f[2], about: f[3], names: (f[4] ?? "").split(" ").filter(n => n !== ""), choice: choice })
            } else if (f[0] === "@@row") {
                entries.push({ kind: "step", step: f[1], icon: f[2], label: f[3], about: f[4], names: null, choice: choice })
            }
        }
        root.needs = needs
        root.entries = entries
        root.read = true
    }

    onBegunChanged: {
        root.follow = true
        glide.go(0)
    }

    onNowStepChanged: {
        if (!root.follow || root.nowAt < 0)
            return
        const row = list.itemAt(root.nowAt)
        if (row)
            glide.go(Math.max(0, Math.min(scroll.maxY, row.y - 86)))
    }

    Process {
        running: root.load
        command: ["bash", Quickshell.shellDir + "/install.sh", "--plan-data"]
        environment: ({ NEBULA_INSTALL_DIR: Quickshell.shellDir, LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { id: said }
        onExited: root.parse(said.text)
    }

    CustomCircularLoader {
        anchors.centerIn: parent
        visible: !root.read
        size: 48
        trackWidth: 5
        trackColor: "transparent"
    }

    CustomText {
        anchors.fill: parent
        visible: root.read && root.entries.length === 0
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.2
        content: "The list couldn't be read. To see it, run bash install.sh --plan in a terminal."
        size: 16
        weight: 400
        customColor: Colors.surfaceVariantText
    }

    Column {
        id: ready

        opacity: root.entries.length > 0 ? 1 : 0
        width: parent.width
        spacing: 8

        Repeater {
            model: root.lacking.concat([{ stage: "ok", label: root.lacking.length > 0 ? "The rest is ready" : "This computer is ready", detail: root.have }])

            Item {
                id: need

                required property var modelData
                width: ready.width
                height: says.height

                MaterialIconSymbol {
                    id: mark
                    anchors.verticalCenter: parent.verticalCenter
                    content: need.modelData.stage === "ok" ? "check_circle" : "warning"
                    fill: 1
                    iconSize: 24
                    customColor: need.modelData.stage === "ok" ? Colors.primary : Colors.tertiary
                }

                Column {
                    id: says

                    anchors {
                        left: mark.right
                        leftMargin: 14
                        right: parent.right
                    }
                    spacing: 1

                    CustomText {
                        width: parent.width
                        content: need.modelData.label
                        size: 16
                        weight: 600
                    }

                    CustomText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        content: need.modelData.detail.charAt(0).toUpperCase() + need.modelData.detail.slice(1)
                        size: 13
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }
    }

    SmoothFlickable {
        id: scroll

        anchors {
            left: parent.left
            right: parent.right
            top: ready.bottom
            topMargin: 6
            bottom: parent.bottom
            leftMargin: -10
            rightMargin: -10
            bottomMargin: -10
        }
        visible: root.entries.length > 0
        fadeSize: 40
        contentHeight: body.height + 10
        onMovementStarted: root.follow = false

        NumberAnimation {
            id: glide

            function go(y) {
                glide.stop()
                glide.to = y
                glide.start()
            }

            target: scroll
            property: "contentY"
            duration: 420
            easing.type: Easing.OutCubic
        }

        Column {
            id: body

            x: 10
            width: scroll.width - 20

            Repeater {
                id: list
                model: root.rows

                SetupCheckRow {
                    id: row

                    required property var modelData
                    required property int index

                    width: body.width
                    entry: row.modelData
                    stage: row.heading ? "" : root.stageOf(row.modelData, row.index, root.runner.states, root.runner.seenRev, root.nowAt)
                    note: row.heading ? "" : root.noteOf(row.modelData, row.stage, root.runner.states, root.runner.seenRev)
                    names: row.heading ? "" : root.namesOf(row.modelData, row.stage)
                }
            }
        }
    }
}
