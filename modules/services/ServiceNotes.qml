pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings

Singleton {
    id: root

    readonly property string path: Paths.configDir + "/notes.json"
    readonly property var colors: ({ butter: "#f1d99a", sage: "#c9d6a3", blush: "#efb9ad", sky: "#b7cfe6", lilac: "#d3c5ea", sand: "#e4d3bd" })
    readonly property var colorKeys: ["butter", "sage", "blush", "sky", "lilac", "sand"]
    readonly property string defaultSide: SettingsConfig.general.notesSide ?? "L"

    property var notes: []
    property bool loaded: false
    property string openId: ""

    signal requestOpen(string id)

    function uid() {
        return Date.now().toString(36) + Math.floor(Math.random() * 1e6).toString(36)
    }

    function find(id) {
        return root.notes.find(n => n.id === id) ?? null
    }

    function copy(n) {
        return Object.assign({}, n, { todo: n.todo.map(t => t.slice()) })
    }

    function mutate(id, fn) {
        let hit = false
        root.notes = root.notes.map(n => {
            if (n.id !== id)
                return n
            hit = true
            const c = root.copy(n)
            fn(c)
            return c
        })
        if (hit)
            save.restart()
    }

    function add(side, y) {
        side = side ?? root.defaultSide
        const onSide = root.notes.filter(n => n.side === side).map(n => n.y)
        const n = {
            id: root.uid(),
            c: root.colorKeys[root.notes.length % root.colorKeys.length],
            title: "New note",
            body: "",
            todo: [],
            at: Date.now(),
            side: side,
            y: y ?? (onSide.length ? Math.min(0.88, Math.max(...onSide) + 0.09) : 0.22)
        }
        root.notes = root.notes.concat([n])
        save.restart()
        return n.id
    }

    function update(id, patch) {
        root.mutate(id, n => {
            Object.assign(n, patch)
            if (!("side" in patch) && !("y" in patch))
                n.at = Date.now()
        })
    }

    function relayout(next, side) {
        const row = next.filter(o => o.side === side).sort((a, b) => a.y - b.y)
        row.forEach((o, i) => o.y = (i + 1) / (row.length + 1))
        root.notes = next
        save.restart()
    }

    function place(id, side, y) {
        if (!root.find(id))
            return
        root.relayout(root.notes.map(n => n.id === id ? Object.assign(root.copy(n), { side: side, y: y }) : root.copy(n)), side)
    }

    function moveAll(side) {
        root.relayout(root.notes.map(n => Object.assign(root.copy(n), { side: side })), side)
    }

    function remove(id) {
        root.notes = root.notes.filter(n => n.id !== id)
        if (root.openId === id)
            root.openId = ""
        save.restart()
    }

    function setTodo(id, index, done) {
        root.mutate(id, n => {
            if (!n.todo[index])
                return
            n.todo[index][1] = done
            n.at = Date.now()
        })
    }

    function parseWhen(text) {
        const m = /\s*@\s*(tomorrow\s+|tmrw\s+)?(\d{1,2})(?::|\.)?(\d{2})?\s*(am|pm)?\s*$/i.exec(text)
        if (!m)
            return { text: text.trim(), at: 0 }
        let h = Number(m[2])
        const min = Number(m[3] ?? 0)
        const ap = (m[4] ?? "").toLowerCase()
        if (ap === "pm" && h < 12)
            h += 12
        if (ap === "am" && h === 12)
            h = 0
        if (h > 23 || min > 59)
            return { text: text.trim(), at: 0 }
        const d = new Date()
        d.setHours(h, min, 0, 0)
        if (m[1] || d.getTime() <= Date.now())
            d.setDate(d.getDate() + 1)
        return { text: text.slice(0, m.index).trim(), at: d.getTime() }
    }

    function addTodo(id, text, at) {
        if (String(text ?? "").trim() === "")
            return
        const w = at ? { text: String(text).trim(), at: at } : root.parseWhen(String(text))
        if (w.text === "")
            return
        root.mutate(id, n => {
            n.todo = n.todo.concat([w.at ? [w.text, false, w.at, false] : [w.text, false]])
            n.at = Date.now()
        })
    }

    function setRemind(id, index, at) {
        root.mutate(id, n => {
            const t = n.todo[index]
            if (!t)
                return
            n.todo[index] = at ? [t[0], t[1], at, false] : [t[0], t[1]]
        })
    }

    function noteByTitle(title) {
        const want = String(title ?? "").trim().toLowerCase()
        return root.notes.find(n => String(n.title ?? "").trim().toLowerCase() === want) ?? null
    }

    property var pendingTasks: []

    function addTask(text, noteTitle, at) {
        const title = String(noteTitle ?? "").trim() || "Today"
        if (!root.loaded) {
            root.pendingTasks = root.pendingTasks.concat([{ text: text, note: title, at: at }])
            return { id: "", title: title }
        }
        let n = root.noteByTitle(title)
        let id = n?.id ?? ""
        if (!id) {
            id = root.add()
            root.update(id, { title: title })
        }
        root.addTodo(id, text, at)
        return { id: id, title: title }
    }

    function flushPending() {
        const list = root.pendingTasks
        root.pendingTasks = []
        for (const t of list)
            root.addTask(t.text, t.note, t.at)
    }

    function openTasks() {
        const out = []
        for (const n of root.notes)
            n.todo.forEach((t, i) => {
                if (!t[1])
                    out.push({ note: n.title, text: t[0], at: t[2] ?? 0 })
            })
        return out
    }

    function whenText(ms) {
        if (!ms)
            return ""
        const d = new Date(ms), now = new Date()
        const t = Qt.formatTime(d, "HH:mm")
        if (d.toDateString() === now.toDateString())
            return t
        const tm = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)
        if (d.toDateString() === tm.toDateString())
            return "Tomorrow " + t
        return Qt.formatDate(d, "ddd d MMM") + " " + t
    }

    property real now: Date.now()

    function checkReminders() {
        root.now = Date.now()
        const due = []
        for (const n of root.notes)
            n.todo.forEach((t, i) => {
                if (!t[1] && t[2] && !t[3] && t[2] <= root.now)
                    due.push({ id: n.id, i: i, text: t[0], note: n.title })
            })
        if (due.length === 0)
            return
        for (const d of due)
            ServiceNotification.sendNotification("Reminder · " + d.note, d.text, "Sticky notes", "alarm")
        const ids = due.map(d => d.id + ":" + d.i)
        root.notes = root.notes.map(n => {
            if (!due.some(d => d.id === n.id))
                return n
            const c = root.copy(n)
            c.todo.forEach((t, i) => {
                if (ids.indexOf(n.id + ":" + i) >= 0)
                    t[3] = true
            })
            return c
        })
        save.restart()
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.loaded
        triggeredOnStart: true
        onTriggered: root.checkReminders()
    }

    function removeTodo(id, index) {
        root.mutate(id, n => n.todo = n.todo.filter((_, i) => i !== index))
    }

    function ago(ms) {
        const m = Math.round((Date.now() - ms) / 60000)
        if (m < 1) return "just now"
        if (m < 60) return m + " min ago"
        const d = new Date(ms), now = new Date()
        if (d.toDateString() === now.toDateString()) return "today " + Qt.formatTime(d, "hh:mm")
        const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "yesterday"
        return Qt.formatDate(d, "d MMM")
    }

    Timer {
        id: save
        interval: 600
        onTriggered: {
            if (!root.loaded) {
                save.restart()
                return
            }
            store.setText(JSON.stringify({ v: 1, notes: root.notes }, null, 1))
        }
    }

    FileView {
        id: store
        path: root.path
        blockLoading: false
        onLoaded: {
            if (root.loaded)
                return
            let disk = []
            try {
                const d = JSON.parse(text())
                disk = Array.isArray(d.notes) ? d.notes : []
            } catch (e) {
            }
            const early = root.notes.filter(n => !disk.some(f => f.id === n.id))
            root.notes = disk.concat(early)
            root.loaded = true
            root.flushPending()
            if (early.length)
                save.restart()
        }
        onLoadFailed: {
            root.loaded = true
            root.flushPending()
        }
    }

    IpcHandler {
        target: "notes"
        function add(): void { root.requestOpen(root.add()) }
        function close(): void { root.openId = "" }
    }

    GlobalShortcut {
        name: "note"
        description: "Add a sticky note on the screen edge"
        onPressed: root.requestOpen(root.add())
    }
}
