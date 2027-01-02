import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root

    visible: false

    property var states: ({})
    property var warnings: []
    property string failedCommand: ""
    property int failedCode: 0
    property string fatal: ""
    property bool finished: false
    property bool asking: false
    property bool replied: false
    property double since: 0
    property int pkgTotal: 0
    property int pkgGot: 0
    property int pkgPlaced: 0
    property int pkgRuns: 0
    property real pkgShare: 0
    property var placed: ({})
    property var fetched: ({})
    property string lastSeen: ""
    property int seenRev: 0
    readonly property string current: root._current
    property bool started: false
    property int exitCode: -1
    readonly property bool running: proc.running
    readonly property bool waitingForAnswer: root.failedCommand !== ""

    property string _password: ""
    property string _current: ""

    readonly property ListModel log: ListModel {}

    signal ended(bool ok)

    function reply(text) {
        if (!proc.running)
            return
        root.asking = false
        root.replied = true
        proc.write(text + "\n")
    }

    function _see(list, name) {
        list[name] = true
        root.lastSeen = name
        root.seenRev += 1
    }

    function _packageLine(text) {
        const got = /^\s*(\S+)-[^-\s]+-[^-\s]+-[^-\s]+ downloading\.\.\.$/.exec(text)
        const put = /^(?:installing|upgrading|reinstalling|downgrading) (\S+)\.\.\.$/.exec(text)
        if (got)
            root._see(root.fetched, got[1])
        else if (put)
            root._see(root.placed, put[1])
        const total = /^Packages \((\d+)\)/.exec(text)
        if (total) {
            root.pkgTotal = parseInt(total[1])
            root.pkgGot = 0
            root.pkgPlaced = 0
            root.pkgRuns += 1
            return
        }
        if (root.pkgTotal === 0)
            return
        if (got)
            root.pkgGot = Math.min(root.pkgTotal, root.pkgGot + 1)
        else if (put)
            root.pkgPlaced = Math.min(root.pkgTotal, root.pkgPlaced + 1)
        else
            return
        const part = root.pkgPlaced > 0 ? 0.6 + 0.4 * root.pkgPlaced / root.pkgTotal : 0.6 * root.pkgGot / root.pkgTotal
        root.pkgShare = Math.max(root.pkgShare, root.pkgRuns === 1 ? 0.85 * part : 0.85 + 0.1 * part)
    }

    function start(groups, args, password) {
        root.states = ({})
        root.warnings = []
        root.failedCommand = ""
        root.fatal = ""
        root.finished = false
        root.exitCode = -1
        root.asking = false
        root.replied = false
        root.since = Date.now()
        root.pkgTotal = 0
        root.pkgGot = 0
        root.pkgPlaced = 0
        root.pkgRuns = 0
        root.pkgShare = 0
        root.placed = ({})
        root.fetched = ({})
        root.lastSeen = ""
        root.seenRev += 1
        root._current = ""
        root.log.clear()
        root._password = password
        root.started = true
        proc.command = ["bash", Quickshell.shellDir + "/install.sh", "--wizard-run", "--steps", groups.join(",")].concat(args)
        proc.running = true
    }

    function answer(choice) {
        if (!proc.running)
            return
        root.failedCommand = ""
        root._setState(root._current, "running")
        proc.write(choice + "\n")
    }

    function stop() {
        if (root.waitingForAnswer)
            root.answer("e")
        else if (proc.running)
            proc.signal(15)
    }

    function _setState(id, value) {
        if (id === "")
            return
        const next = Object.assign({}, root.states)
        next[id] = value
        root.states = next
    }

    function _append(text, kind) {
        root.log.append({ line: text, kind: kind })
        if (root.log.count > 600)
            root.log.remove(0, root.log.count - 600)
    }

    function _chunk(data, kind) {
        for (const raw of data.split("\n")) {
            const text = raw.replace(/\r$/, "")
            if (kind === "err") {
                if (text.trim() !== "")
                    root._append(text.replace(/\x1b\[[0-9;]*[A-Za-z]/g, ""), "err")
            } else {
                root._line(text)
            }
        }
    }

    function _line(text) {
        if (!text.startsWith("@@")) {
            root._packageLine(text)
            if (text.trim() !== "")
                root._append(text.replace(/\x1b\[[0-9;]*[A-Za-z]/g, ""), text.indexOf("✓") >= 0 ? "ok" : "out")
            return
        }
        const sp = text.indexOf(" ")
        const tag = sp < 0 ? text.slice(2) : text.slice(2, sp)
        const rest = sp < 0 ? "" : text.slice(sp + 1)
        if (tag === "group") {
            root._setState(root._current, "done")
            root._current = rest
            root.since = Date.now()
            root.pkgTotal = 0
            root._setState(rest, "running")
        } else if (tag === "fail") {
            const sp2 = rest.indexOf(" ")
            root.failedCode = parseInt(rest.slice(0, sp2)) || 1
            root.failedCommand = rest.slice(sp2 + 1)
            root._setState(root._current, "failed")
        } else if (tag === "answers") {
            root._setState(root._current, "done")
            root._current = ""
            root.asking = true
        } else if (tag === "warn") {
            root.warnings = root.warnings.concat([rest])
        } else if (tag === "die") {
            root.fatal = rest
        } else if (tag === "done") {
            root._setState(root._current, "done")
            root._current = ""
            root.finished = true
        }
    }

    Process {
        id: proc

        stdinEnabled: true
        environment: ({ NEBULA_INSTALL_DIR: Quickshell.shellDir, LC_ALL: "C.UTF-8" })

        onStarted: {
            proc.write(root._password + "\n")
            root._password = ""
        }

        stdout: SplitParser {
            onRead: data => root._chunk(data, "out")
        }

        stderr: SplitParser {
            onRead: data => root._chunk(data, "err")
        }

        onExited: code => {
            root.exitCode = code
            root.failedCommand = ""
            root.asking = false
            if (!root.finished) {
                root._setState(root._current, "failed")
                if (root.fatal === "")
                    root.fatal = code === 0 ? "The installer stopped early." : "The installer stopped with code " + code + "."
            }
            root.ended(code === 0 && root.finished)
        }
    }
}
