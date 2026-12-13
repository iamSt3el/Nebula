pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings

Singleton {
    id: root

    readonly property string cli: Paths.cli
    readonly property string journalPath: Paths.stateDir + "/words.json"

    property var journal: []
    property var wotd: null
    property bool wotdLoading: false
    property string wotdAudio: ""
    property string today: Qt.formatDate(new Date(), "yyyy-MM-dd")
    property int users: 0

    property real nowSec: Date.now() / 1000
    readonly property int total: root.journal.length
    readonly property int thisWeek: root.journal.filter(e => (e.added ?? 0) > root.nowSec - 7 * 86400).length
    readonly property var due: root.journal.filter(e => (e.due ?? 0) <= root.nowSec)
    readonly property int usedCount: root.journal.filter(e => (e.stage ?? 1) >= 3).length
    readonly property bool wotdSaved: !!root.wotd && root.journal.some(e => (e.w ?? "").toLowerCase() === root.wotd.word.toLowerCase())

    signal journalRequested(string word)
    signal practiced(var result)

    function retain() {
        root.users += 1
        if (!root.wotd)
            root.refreshWotd()
    }

    function release() {
        root.users = Math.max(0, root.users - 1)
    }

    function parse(t) {
        try {
            return JSON.parse(t)
        } catch (e) {
            return { ok: false }
        }
    }

    function refreshWotd() {
        if (wotdProc.running)
            return
        root.wotdLoading = true
        wotdProc.running = true
    }

    function openJournal(word) {
        root.nowSec = Date.now() / 1000
        root.journalRequested(word ?? "")
    }

    property var writes: []

    function write(cmd) {
        root.writes = root.writes.concat([cmd])
        if (!writeProc.running)
            root.nextWrite()
    }

    function nextWrite() {
        if (root.writes.length === 0) {
            store.reload()
            return
        }
        writeProc.command = root.writes[0]
        root.writes = root.writes.slice(1)
        writeProc.running = true
    }

    function save(word, ctx, def, pos, ipa) {
        root.write([root.cli, "words", "save", word, ctx ?? "", def ?? "", pos ?? "", ipa ?? ""])
    }

    function saveWotd() {
        if (!root.wotd || root.wotdSaved)
            return
        root.save(root.wotd.word, root.wotd.ex ?? "", root.wotd.def ?? "", root.wotd.pos ?? "", root.wotd.ipa ?? "")
    }

    function remove(word) {
        root.write([root.cli, "words", "journal", "delete", word])
    }

    function review(word, knew) {
        root.write([root.cli, "words", "journal", "review", word, knew ? "knew" : "again"])
    }

    function practice(word, sentence) {
        if (practiceProc.running)
            return
        practiceProc.word = word
        practiceProc.command = [root.cli, "words", "journal", "practice", word, sentence]
        practiceProc.running = true
    }

    readonly property bool practising: practiceProc.running

    function speak(text) {
        const t = String(text ?? "").trim()
        if (t === "")
            return
        playProc.running = false
        speakProc.running = false
        if (root.wotd && t === root.wotd.word && root.wotdAudio !== "") {
            playProc.command = ["pw-play", root.wotdAudio]
            playProc.running = true
            return
        }
        speakProc.command = [root.cli, "words", "speak", t]
        speakProc.running = true
    }

    FileView {
        id: store
        path: root.journalPath
        blockLoading: false
        watchChanges: true
        printErrors: false
        onFileChanged: store.reload()
        onLoaded: {
            const d = root.parse(store.text())
            root.nowSec = Date.now() / 1000
            root.journal = Array.isArray(d) ? d : []
        }
        onLoadFailed: root.journal = []
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.users > 0
        onTriggered: {
            root.nowSec = Date.now() / 1000
            const t = Qt.formatDate(new Date(), "yyyy-MM-dd")
            if (t !== root.today) {
                root.today = t
                root.refreshWotd()
            }
        }
    }

    Timer {
        id: retryTimer
        interval: 5 * 60000
        onTriggered: if (root.users > 0 && !root.wotd) root.refreshWotd()
    }

    Process {
        id: wotdProc
        command: [root.cli, "words", "wotd"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wotdLoading = false
                const d = root.parse(text)
                if (!d.ok) {
                    retryTimer.restart()
                    return
                }
                root.wotd = d
                root.wotdAudio = ""
                wotdVoice.command = [root.cli, "words", "speak", d.word, "--prefetch"]
                wotdVoice.running = true
            }
        }
    }

    Process {
        id: wotdVoice
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text)
                if (d.ok && d.path)
                    root.wotdAudio = d.path
            }
        }
    }

    Process {
        id: practiceProc
        property string word: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text)
                d.word = practiceProc.word
                root.practiced(d)
                store.reload()
            }
        }
    }

    Process {
        id: writeProc
        onExited: Qt.callLater(root.nextWrite)
    }

    Process {
        id: playProc
    }

    Process {
        id: speakProc
    }
}
