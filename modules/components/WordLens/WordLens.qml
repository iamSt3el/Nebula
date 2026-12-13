pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings
import qs.modules.utils
import qs.modules.services

Scope {
    id: lens

    property bool open: false
    property string mode: ""
    property string text: ""
    property string screenName: ""
    property real px: 0
    property real py: 0
    property string strip: ""
    property bool busy: false
    property var word: null
    property var report: null
    property string error: ""
    property var accepted: ({})
    property bool saved: false
    property int tab: 0
    property int altIndex: 0
    property int issueIndex: 0
    property bool coldStart: false
    property var history: []
    property var speech: ({})
    property string voiceLabel: ""
    property string speaking: ""
    property var prefetchQueue: []
    property string journalWord: ""
    property Item keyItem: null

    readonly property string cli: Paths.cli

    onAltIndexChanged: if (lens.tab === 1 && lens.chosen) lens.prefetch(lens.chosen.w)
    onTabChanged: if (lens.tab === 1 && lens.chosen) lens.prefetch(lens.chosen.w)

    readonly property var alts: lens.word?.alts ?? []
    readonly property var chosen: lens.alts.length > 0 ? lens.alts[Math.min(lens.altIndex, lens.alts.length - 1)] : null
    readonly property var issues: lens.report?.issues ?? []

    readonly property string fixedText: {
        const r = lens.report
        if (!r)
            return ""
        const picks = lens.issues.filter(i => lens.accepted[i.id] !== undefined).sort((a, b) => b.offset - a.offset)
        let t = r.text
        let floor = t.length + 1
        for (const i of picks) {
            if (i.offset + i.length > floor)
                continue
            t = t.slice(0, i.offset) + lens.accepted[i.id] + t.slice(i.offset + i.length)
            floor = i.offset
        }
        return t
    }
    readonly property int fixCount: Object.keys(lens.accepted).length
    readonly property int fixableErrors: lens.issues.filter(i => i.kind === "error" && i.replacement !== null && i.replacement !== undefined).length

    function parse(t) {
        try {
            return JSON.parse(t)
        } catch (e) {
            return { ok: false, error: "Something went wrong reading the result" }
        }
    }

    function trigger() {
        if (lens.open) {
            lens.close()
            return
        }
        if (grabProc.running)
            return
        grabProc.running = true
    }

    function begin(d) {
        lens.text = (d.text ?? "").trim()
        lens.screenName = d.monitor ?? ""
        lens.px = d.x ?? 0
        lens.py = d.y ?? 0
        lens.strip = d.strip ?? ""
        lens.word = null
        lens.report = null
        lens.error = ""
        lens.accepted = ({})
        lens.saved = false
        lens.tab = 0
        lens.altIndex = 0
        lens.issueIndex = 0
        lens.history = []
        const n = lens.text === "" ? 0 : lens.text.split(/\s+/).length
        if (n === 0)
            lens.mode = "empty"
        else if (n <= 3 && lens.text.length <= 48)
            lens.mode = "word"
        else
            lens.mode = "coach"
        lens.open = true
        if (lens.mode === "word") {
            lens.prefetchQueue = []
            lens.prefetch(lens.clean(lens.text))
            lens.lookup(lens.text, true)
        }
        else if (lens.mode === "coach")
            lens.check()
    }

    function lookup(t, withStrip) {
        lens.busy = true
        lens.error = ""
        lens.saved = false
        lens.altIndex = 0
        const cmd = [lens.cli, "words", "lookup", t]
        if (withStrip && lens.strip !== "")
            cmd.push("--strip", lens.strip)
        lookupProc.running = false
        lookupProc.command = cmd
        lookupProc.running = true
    }

    function lookupOther(w) {
        if (!w || lens.busy)
            return
        if (lens.word)
            lens.history = lens.history.concat([lens.word])
        lens.tab = 0
        lens.prefetch(w)
        lens.lookup(w, false)
    }

    function back() {
        if (lens.history.length === 0)
            return
        lens.word = lens.history[lens.history.length - 1]
        lens.history = lens.history.slice(0, -1)
        lens.altIndex = 0
        lens.saved = false
    }

    function check() {
        lens.busy = true
        lens.error = ""
        lens.coldStart = false
        statusProc.running = true
        checkProc.running = false
        checkProc.command = [lens.cli, "words", "check", lens.text]
        checkProc.running = true
    }

    function close() {
        lens.open = false
        lens.busy = false
        lookupProc.running = false
        checkProc.running = false
    }

    function typeBack(t) {
        if (t === undefined || t === null)
            return
        lens.close()
        typeTimer.payload = t
        typeTimer.restart()
    }

    function copy(t) {
        if (!t)
            return
        Quickshell.execDetached(["wl-copy", "--", t])
    }

    function clean(t) {
        return String(t ?? "").replace(/\s+/g, " ").replace(/^[\s"'“”‘’.,;:!?()\[\]{}<>]+|[\s"'“”‘’.,;:!?()\[\]{}<>]+$/g, "")
    }

    function prefetch(t) {
        t = lens.clean(t)
        if (t === "" || lens.speech[t])
            return
        if (prefetchProc.running) {
            if (prefetchProc.target !== t && lens.prefetchQueue.indexOf(t) < 0)
                lens.prefetchQueue = [t].concat(lens.prefetchQueue)
            return
        }
        prefetchProc.target = t
        prefetchProc.command = [lens.cli, "words", "speak", t, "--prefetch"]
        prefetchProc.running = true
    }

    function speak(t) {
        t = lens.clean(t)
        if (t === "")
            return
        lens.speaking = t
        playProc.running = false
        speakProc.running = false
        const path = lens.speech[t]
        if (path) {
            playProc.command = ["pw-play", path]
            playProc.running = true
        } else {
            speakProc.target = t
            speakProc.command = [lens.cli, "words", "speak", t, "--audio", lens.word?.audio ?? ""]
            speakProc.running = true
        }
    }

    function say() {
        lens.speak(lens.word?.word ?? lens.text)
    }

    function nextVoice() {
        if (!voiceProc.running)
            voiceProc.running = true
    }

    function sentence() {
        const c = lens.word?.context
        if (!c)
            return ""
        return (c.before + c.match + c.after).trim()
    }

    function save() {
        if (!lens.word || lens.saved)
            return
        const first = lens.word.senses?.[0] ?? {}
        const ex = lens.sentence() || (first.ex ?? "")
        ServiceWords.save(lens.word.word, ex, first.def ?? "", first.pos ?? "", lens.word.ipa ?? "")
        lens.saved = true
    }

    function openJournal(word) {
        lens.journalWord = word ?? ""
        if (lens.open && lens.mode === "journal")
            return
        lookupProc.running = false
        checkProc.running = false
        lens.busy = false
        if (!lens.open)
            lens.screenName = Hyprland.focusedMonitor?.name ?? ""
        lens.mode = "journal"
        lens.open = true
        lens.refocus()
    }

    function refocus() {
        if (lens.keyItem)
            lens.keyItem.forceActiveFocus()
    }

    function toggleFix(i) {
        if (!i || i.replacement === null || i.replacement === undefined)
            return
        const a = Object.assign({}, lens.accepted)
        if (a[i.id] !== undefined)
            delete a[i.id]
        else
            a[i.id] = i.replacement
        lens.accepted = a
    }

    function fixAllErrors() {
        const a = Object.assign({}, lens.accepted)
        for (const i of lens.issues)
            if (i.kind === "error" && i.replacement !== null && i.replacement !== undefined)
                a[i.id] = i.replacement
        lens.accepted = a
    }

    Timer {
        id: typeTimer
        property string payload: ""
        interval: 220
        onTriggered: {
            typeProc.command = ["sh", "-c", "printf %s \"$1\" | wtype -", "sh", typeTimer.payload]
            typeProc.running = true
        }
    }

    Process {
        id: typeProc
    }

    Process {
        id: prefetchProc
        property string target: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const d = lens.parse(text)
                if (d.ok && d.path) {
                    const m = Object.assign({}, lens.speech)
                    m[prefetchProc.target] = d.path
                    lens.speech = m
                    lens.voiceLabel = d.voice ?? ""
                }
                if (lens.prefetchQueue.length > 0) {
                    const next = lens.prefetchQueue[0]
                    lens.prefetchQueue = lens.prefetchQueue.slice(1)
                    Qt.callLater(lens.prefetch, next)
                }
            }
        }
    }

    Process {
        id: playProc
        onRunningChanged: if (!running) lens.speaking = ""
    }

    Process {
        id: speakProc
        property string target: ""
        onRunningChanged: if (!running) lens.speaking = ""
        stdout: StdioCollector {
            onStreamFinished: {
                const d = lens.parse(text)
                if (d.ok && d.path) {
                    const m = Object.assign({}, lens.speech)
                    m[speakProc.target] = d.path
                    lens.speech = m
                    lens.voiceLabel = d.voice ?? lens.voiceLabel
                }
            }
        }
    }

    Process {
        id: voiceProc
        command: [lens.cli, "words", "voice", "next"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = lens.parse(text)
                if (!d.ok)
                    return
                lens.voiceLabel = d.label
                lens.speech = ({})
                lens.prefetchQueue = []
                if (lens.open && lens.mode === "word")
                    lens.say()
            }
        }
    }

    Process {
        id: grabProc
        command: [lens.cli, "words", "grab"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = lens.parse(text)
                if (d.ok)
                    lens.begin(d)
            }
        }
    }

    Process {
        id: lookupProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!lens.open)
                    return
                lens.busy = false
                const d = lens.parse(text)
                if (!d.ok) {
                    lens.error = d.error ?? "Lookup failed"
                    return
                }
                lens.word = d
                const ex = (d.senses ?? []).map(x => x.ex).filter(x => !!x)
                if (ex.length > 0)
                    lens.prefetch(ex[0])
            }
        }
    }

    Process {
        id: statusProc
        command: [lens.cli, "words", "lt-status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = lens.parse(text)
                lens.coldStart = d.ok && d.installed && !d.running && lens.busy
            }
        }
    }

    Process {
        id: checkProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!lens.open)
                    return
                lens.busy = false
                lens.coldStart = false
                const d = lens.parse(text)
                if (!d.ok) {
                    lens.error = d.error ?? "Check failed"
                    return
                }
                lens.report = d
            }
        }
    }

    Connections {
        target: ServiceWords
        function onJournalRequested(word) {
            lens.openJournal(word)
        }
    }

    GlobalShortcut {
        name: "wordJournal"
        description: "Word journal — saved words, review and practice"
        onPressed: lens.open && lens.mode === "journal" ? lens.close() : lens.openJournal("")
    }

    GlobalShortcut {
        name: "words"
        description: "Word lens — explain, improve or check the selected text"
        onPressed: lens.trigger()
    }

    IpcHandler {
        target: "words"
        function toggle(): void { lens.trigger() }
        function close(): void { lens.close() }
        function journal(): void { lens.openJournal("") }
    }

    Loader {
        active: lens.open
        visible: active

        sourceComponent: PanelWindow {
            id: win

            screen: Quickshell.screens.find(s => s.name === lens.screenName) ?? Quickshell.screens[0]
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:wordlens"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            MouseArea {
                anchors.fill: parent
                onClicked: lens.close()
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Component.onCompleted: lens.keyItem = keys

                Keys.onPressed: event => {
                    const k = event.key
                    if (lens.mode === "journal") {
                        if (journalLoader.item && journalLoader.item.handleKey(event))
                            event.accepted = true
                        return
                    }
                    if (k === Qt.Key_Escape) {
                        lens.close()
                    } else if (lens.mode === "word") {
                        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                            lens.tab = lens.tab === 0 ? 1 : 0
                        } else if (k === Qt.Key_Down || k === Qt.Key_J) {
                            lens.tab = 1
                            lens.altIndex = Math.min(lens.altIndex + 1, Math.max(0, lens.alts.length - 1))
                        } else if (k === Qt.Key_Up || k === Qt.Key_K) {
                            lens.tab = 1
                            lens.altIndex = Math.max(0, lens.altIndex - 1)
                        } else if (k >= Qt.Key_1 && k <= Qt.Key_6) {
                            const n = k - Qt.Key_1
                            if (lens.tab === 1 && n < lens.alts.length)
                                lens.altIndex = n
                            else if (lens.tab === 0 && n < (lens.word?.similar ?? []).length)
                                lens.lookupOther(lens.word.similar[n])
                        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                            if (lens.tab === 1 && lens.chosen)
                                lens.typeBack(lens.chosen.w)
                            else
                                lens.tab = 1
                        } else if (k === Qt.Key_P) {
                            if (lens.tab === 1 && lens.chosen)
                                lens.speak(lens.chosen.w)
                            else
                                lens.say()
                        } else if (k === Qt.Key_E) {
                            const ex = (lens.word?.senses ?? []).map(x => x.ex).filter(x => !!x)
                            if (ex.length > 0)
                                lens.speak(ex[0])
                        } else if (k === Qt.Key_V) {
                            lens.nextVoice()
                        } else if (k === Qt.Key_S) {
                            lens.save()
                        } else if (k === Qt.Key_C) {
                            lens.copy(lens.tab === 1 && lens.chosen ? lens.chosen.w : lens.word?.word)
                        } else if (k === Qt.Key_Backspace) {
                            lens.back()
                        } else {
                            return
                        }
                    } else if (lens.mode === "coach") {
                        if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab) {
                            lens.issueIndex = Math.min(lens.issueIndex + 1, Math.max(0, lens.issues.length - 1))
                        } else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab) {
                            lens.issueIndex = Math.max(0, lens.issueIndex - 1)
                        } else if (k === Qt.Key_F || k === Qt.Key_Space) {
                            lens.toggleFix(lens.issues[lens.issueIndex])
                        } else if (k === Qt.Key_A) {
                            lens.fixAllErrors()
                        } else if (k === Qt.Key_C) {
                            lens.copy(lens.fixedText)
                        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                            if (lens.fixCount > 0)
                                lens.typeBack(lens.fixedText)
                        } else {
                            return
                        }
                    } else {
                        return
                    }
                    event.accepted = true
                }
            }

            WordCard {
                id: card
                visible: lens.mode === "word" || lens.mode === "empty"
                lens: lens
                readonly property bool above: lens.py > (win.screen?.height ?? win.height) * 0.55
                x: Math.round(Math.max(16, Math.min(lens.px - 48, win.width - card.width - 16)))
                y: Math.round(above ? Math.max(16, lens.py - 26 - card.height)
                                    : Math.max(16, Math.min(lens.py + 26, win.height - card.height - 16)))
            }

            Loader {
                id: journalLoader
                active: lens.mode === "journal"
                width: Math.min(580, win.width - 32)
                height: Math.min(win.height - 64, Math.max(360, journalLoader.item?.preferredHeight ?? 480))
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                sourceComponent: JournalSheet {
                    lens: lens
                    focusWord: lens.journalWord
                }
            }

            CoachSheet {
                id: sheet
                visible: lens.mode === "coach"
                lens: lens
                readonly property bool onLeft: lens.px > win.width * 0.62
                width: Math.min(420, win.width - 32)
                height: Math.min(win.height - 32, Math.max(360, sheet.contentHeight))
                x: onLeft ? 16 : win.width - width - 16
                y: Math.round((win.height - height) / 2)
            }
        }
    }
}
