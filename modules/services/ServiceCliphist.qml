pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.utils
import qs.modules.settings

Singleton {
    id: root

    // Clipboard history entries (raw strings from cliphist)
    property list<string> entries: []
    property bool isLoading: false
    property real items: entries.length

    // Temp directory for decoded images
    property string cliphistDecodeDir: Paths.home + "/.cache/cliphist-decode"

    property string currentSearchText: ""
    readonly property var filteredEntries: root.currentSearchText.length > 0
        ? root.fuzzyQuery(root.currentSearchText)
        : Array.prototype.slice.call(root.entries)

    // Computed lazily on first search, invalidated when entries change (1500+ entries × Fuzzy.prepare is expensive)
    readonly property var _prep: ({ key: "", list: [] })

    function _ensurePrepared() {
        const key = root.entries.length + "|" + (root.entries[0] ?? "")
        if (root._prep.key !== key) {
            root._prep.key = key
            root._prep.list = entries.map(a => ({ content: Fuzzy.prepare(`${getEntryText(a)}`), entry: a }))
        }
        return root._prep.list
    }

    function fuzzyQuery(search: string): var {
        if (root.sloppySearch) {
            const results = entries.map(obj => ({
                entry: obj,
                score: Levendist.computeScore(getEntryText(obj).toLowerCase(), search.toLowerCase())
            })).filter(item => item.score > root.scoreThreshold)
            .sort((a, b) => b.score - a.score)
            return results
            .map(item => item.entry)
        }

        return Fuzzy.go(search, _ensurePrepared(), {
            all: true,
            key: "content"
        }).map(r => {
            return r.obj.entry
        });
    }

    function updateSearch(searchText){
        root.currentSearchText = searchText
    }
    


    // Check if entry is an image
    function entryIsImage(entry) {
        return !!(/^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(entry))
    }

    function entryKind(entry) {
        if (root.entryIsImage(entry))
            return "image"
        return /^https?:\/\/\S+$/.test(root.getEntryText(entry).trim()) ? "link" : "text"
    }

    function kindOf(entry) {
        const k = root.entryKind(entry)
        if (k !== "text")
            return k
        const t = root.getEntryText(entry).trim()
        if (/^(#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})|(rgb|hsl)a?\([\d.%,\/\s°deg]+\))$/i.test(t))
            return "color"
        if (/^(~\/|\/)[^\s]*$/.test(t))
            return "path"
        if (/[{};]|=>|^(\$ |sudo |git |cd |ls |qs |ssh |rsync |hyprctl |nebula |pacman |yay |npm |python3? )/.test(t))
            return "code"
        return "text"
    }

    function familyOf(entry) {
        const k = root.kindOf(entry)
        return k === "code" || k === "path" ? "text" : k
    }

    function kindIcon(kind) {
        return { code: "code", path: "folder", color: "palette", link: "link", image: "image" }[kind] ?? "notes"
    }

    function colorOf(entry) {
        const t = root.getEntryText(entry).trim()
        const m = /^(rgb|hsl)a?\(([^)]*)\)$/i.exec(t)
        if (!m)
            return t
        const p = m[2].split(/[\s,\/]+/).filter(v => v !== "")
        const n = p.map(parseFloat)
        const a = n[3] === undefined ? 1 : p[3].endsWith("%") ? n[3] / 100 : n[3]
        return m[1].toLowerCase() === "hsl" ? Qt.hsla((((n[0] ?? 0) % 360) + 360) % 360 / 360, (n[1] ?? 0) / 100, (n[2] ?? 0) / 100, a)
            : Qt.rgba((n[0] ?? 0) / 255, (n[1] ?? 0) / 255, (n[2] ?? 0) / 255, a)
    }

    function colorFacts(c) {
        const v = [c.r, c.g, c.b].map(x => Math.round(x * 255))
        return ["#" + v.map(x => x.toString(16).padStart(2, "0")).join(""), "rgb(" + v.join(", ") + ")",
            "hsl(" + Math.round(Math.max(0, c.hslHue) * 360) + ", " + Math.round(c.hslSaturation * 100) + "%, " + Math.round(c.hslLightness * 100) + "%)"]
    }

    function copyJoined(entries) {
        Quickshell.execDetached(["bash", "-c",
            'n=0; for e in "$@"; do [ $n = 1 ] && printf "\\n"; n=1; printf "%s" "$e" | cliphist decode; done | wl-copy', "_"].concat(entries))
    }

    function imageInfo(entry) {
        const m = entry.match(/binary data (.+?) (\w+) (\d+)x(\d+)/)
        if (!m)
            return { size: "", format: "", width: 0, height: 0 }
        return { size: m[1], format: m[2], width: parseInt(m[3]), height: parseInt(m[4]) }
    }

    signal textDecoded(string entryId, string text)
    property var _textCache: ({})
    property var _textOrder: []
    property string _pendingText: ""

    function decodeText(entry) {
        const id = root.getEntryId(entry)
        if (!id)
            return
        if (root._textCache[id] !== undefined) {
            root.textDecoded(id, root._textCache[id])
            return
        }
        root._pendingText = entry
        if (!textProc.running)
            root._startText()
    }

    function _startText() {
        const e = root._pendingText
        root._pendingText = ""
        if (!e)
            return
        textProc.entryId = root.getEntryId(e)
        textProc.command = ["bash", "-c", 'printf "%s" "$1" | cliphist decode', "_", e]
        textProc.running = true
    }

    function _remember(id, text) {
        root._textCache[id] = text
        root._textOrder.push(id)
        while (root._textOrder.length > 20)
            delete root._textCache[root._textOrder.shift()]
    }

    Process {
        id: textProc
        property string entryId: ""
        stdout: StdioCollector { id: textOut }
        onExited: (exitCode, exitStatus) => {
            const text = exitCode === 0 ? textOut.text : ""
            root._remember(textProc.entryId, text)
            root.textDecoded(textProc.entryId, text)
            if (root._pendingText !== "")
                Qt.callLater(root._startText)
        }
    }

    // Get image dimensions from entry
    function getImageDimensions(entry) {
        const match = entry.match(/(\d+)x(\d+)/)
        return match ? { width: parseInt(match[1]), height: parseInt(match[2]) } : { width: 0, height: 0 }
    }

    // Get decoded image path for an entry
    function getImagePath(entry) {
        const entryId = getEntryId(entry)
        return entryId ? `${cliphistDecodeDir}/${entryId}` : ""
    }

    // Decode image entry to temp file
    function decodeImage(entry, callback) {
        const imagePath = getImagePath(entry)

        if (!imagePath) {
            console.error("[Cliphist] Invalid entry for image decode")
            return
        }

        // Check if already decoded, if not decode it
        Quickshell.execDetached([
            "bash", "-c",
            `mkdir -p ${Paths.shq(cliphistDecodeDir)} && [ -f ${Paths.shq(imagePath)} ] || printf '%s' ${Paths.shq(entry)} | cliphist decode > ${Paths.shq(imagePath)}`
        ])

        if (callback) callback(imagePath)
    }

    // Clean up decoded image
    function cleanupImage(entry) {
        const imagePath = getImagePath(entry)
        if (imagePath) {
            Quickshell.execDetached(["rm", "-f", imagePath])
        }
    }

    // Clean up all decoded images
    function cleanupAllImages() {
        Quickshell.execDetached(["bash", "-c", `rm -rf '${cliphistDecodeDir}'`])
    }

    // Refresh clipboard history
    property bool _refreshAgain: false

    function refresh() {
        if (readProc.running) {
            root._refreshAgain = true
            return
        }
        readProc.buffer = []
        readProc.running = true
    }

    Connections {
        target: GlobalStates
        function onClipboardOpenChanged() {
            if (GlobalStates.clipboardOpen)
                root.refresh()
        }
    }

    // Copy entry to clipboard
    function copy(entry) {
        Quickshell.execDetached(["bash", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "_", entry])
    }

    // Delete entry from history
    property var _deleteQueue: []

    function deleteEntry(entry) {
        if (!entry || root._deleteQueue.indexOf(entry) >= 0 || deleteProc.entry === entry)
            return
        root._deleteQueue.push(entry)
        root._nextDelete()
    }

    function _nextDelete() {
        if (deleteProc.running || root._deleteQueue.length === 0)
            return
        deleteProc.entry = root._deleteQueue.shift()
        deleteProc.running = true
    }

    // Wipe all clipboard history
    function wipe() {
        root._deleteQueue = []
        root._textCache = ({})
        root._textOrder = []
        root.cleanupAllImages()
        wipeProc.running = true
    }

    // Get entry ID (first field before tab)
    function getEntryId(entry) {
        const tabIndex = entry.indexOf('\t')
        return tabIndex > 0 ? entry.substring(0, tabIndex) : ""
    }

    // Get entry text (everything after tab)
    function getEntryText(entry) {
        const tabIndex = entry.indexOf('\t')
        return tabIndex > 0 ? entry.substring(tabIndex + 1) : entry
    }

    // Process to read clipboard list
    Process { 
        id: readProc
        property list<string> buffer: []
        command: ["cliphist", "list"]

        stdout: SplitParser {
            onRead: (line) => {
                readProc.buffer.push(line)
            }
        }

        onStarted: {
            root.isLoading = true
        }

        onExited: (exitCode, exitStatus) => {
            root.isLoading = false
            if (exitCode === 0) {
                root.entries = readProc.buffer
            }
            if (root._refreshAgain) {
                root._refreshAgain = false
                Qt.callLater(root.refresh)
            }
        }
    }

    // Process to delete entry
    Process {
        id: deleteProc
        property string entry: ""
        command: ["bash", "-c", 'printf "%s\\n" "$1" | cliphist delete', "_", deleteProc.entry]

        onExited: (exitCode, exitStatus) => {
            const id = root.getEntryId(deleteProc.entry)
            if (id) {
                delete root._textCache[id]
                root.cleanupImage(deleteProc.entry)
            }
            deleteProc.entry = ""
            if (root._deleteQueue.length > 0)
                Qt.callLater(root._nextDelete)
            else
                root.refresh()
        }
    }

    // Process to wipe history
    Process {
        id: wipeProc
        command: ["cliphist", "wipe"]

        onExited: (exitCode, exitStatus) => {
            root.refresh()
        }
    }

    // Listen for clipboard changes (text only)
    Connections {
        target: Quickshell
        function onClipboardTextChanged() {
            delayedUpdateTimer.restart()
        }
    }

    // IPC Handler for external triggers (e.g., from wl-paste hooks)
    IpcHandler {
        target: "cliphistService"

        function update(): void {
            root.refresh()
        }
    }

    // Delayed refresh timer to avoid race conditions
    Timer {
        id: delayedUpdateTimer
        interval: 1000
        repeat: false
        onTriggered: {
            root.refresh()
        }
    }

    Component.onCompleted: {
        refresh()
    }
}
