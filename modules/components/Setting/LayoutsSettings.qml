import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Qt.labs.platform as P
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    readonly property string cli: Quickshell.shellDir + "/bin/nebula"
    property var layouts: []
    readonly property var saved: root.layouts.filter(l => !l.builtin)
    readonly property var ready: root.layouts.filter(l => !!l.builtin)
    property string dir: ""
    property bool canUndo: false
    property var pick: ["bar", "widgets", "panels", "lockscreen"]
    property string toast: ""
    property string busyId: ""
    property string wantedId: ""
    property string armedDelete: ""
    property string selectedId: ""
    readonly property var current: root.layouts.find(l => !!l.current) ?? null
    readonly property var selected: root.layouts.find(l => l.id === root.selectedId) ?? null
    readonly property bool edited: root.wantedId === "" && !!root.current && !root.current.builtin && !!root.current.modified
    readonly property string prettyDir: root.dir.startsWith(Paths.home + "/") ? "~" + root.dir.slice(Paths.home.length) : root.dir
    readonly property string typedName: nameField.typed.trim()
    readonly property var clash: root.typedName === "" ? null : (root.saved.find(l => l.id === root.slug(root.typedName)) ?? null)
    readonly property var sectionMeta: [
        { id: "bar", label: "Bar and dock", icon: "toolbar", hint: "Edges, blocks, items and the dock" },
        { id: "widgets", label: "Widgets", icon: "widgets", hint: "Which widgets and where" },
        { id: "panels", label: "Panel styles", icon: "view_carousel", hint: "Launcher, clipboard, popups" },
        { id: "lockscreen", label: "Lock screen", icon: "lock", hint: "Layout and clock" }
    ]

    function slug(name) {
        const s = name.trim().toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
        return s || "layout"
    }

    property bool refreshPending: false

    function refresh() {
        if (ServiceLayouts.busy || ServiceLayouts.moving) {
            root.refreshPending = true
            return
        }
        root.refreshPending = false
        listProc.running = false
        listProc.running = true
    }

    function setMotion(on) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, { layoutMotion: on })
    }

    function say(message) {
        root.toast = message
        toastTimer.restart()
    }

    function run(args, message) {
        actProc.message = message
        actProc.command = [root.cli, "layout"].concat(args)
        actProc.running = true
    }

    function runLayout(args, message) {
        const page = root
        const ok = ServiceLayouts.run(args, (code, out, err) => {
            try {
                page.busyId = ""
                const e = err.trim().split("\n").pop().replace(/^\[nebula\]\s*/, "")
                page.say(code === 0 ? message : (e || "Something went wrong"))
                page.refresh()
            } catch (x) {}
        })
        if (!ok) {
            root.busyId = ""
            root.wantedId = ""
        }
    }

    function inUse(l) {
        return !!l && (root.wantedId !== "" ? root.wantedId === l.id : !!l.current)
    }

    function brief(l) {
        if (!l)
            return ""
        if (l.builtin && l.about)
            return l.about.split(":")[0]
        const bits = []
        const edges = (l.barSide ?? "").split(" + ").filter(e => e !== "")
        if (edges.length > 0)
            bits.push("Bar along the " + (edges.length > 1 ? edges.slice(0, -1).join(", ") + " and " : "") + edges[edges.length - 1])
        if (l.widgets !== undefined)
            bits.push(l.widgets === 0 ? "no widgets" : l.widgets === 1 ? "1 widget" : l.widgets + " widgets")
        const line = bits.join(", ")
        return line === "" ? root.status(l) : line.charAt(0).toUpperCase() + line.slice(1)
    }

    function openLayout(l, from) {
        if (!l)
            return
        root.selectedId = l.id
        stages.push("layout", from)
    }

    function pickFile() {
        GlobalStates.fileDialogOpen = true
        importPicker.open()
    }

    function apply(l) {
        const modified = !!l.current && !!l.modified
        root.busyId = l.id
        root.wantedId = l.id
        root.runLayout(["load", l.id], (modified ? "Reverted to “" : "Applied “") + l.name + "”")
    }

    function update(l) {
        root.busyId = l.id
        root.run(["update", l.id], "Updated “" + l.name + "”")
    }

    function togglePick(id) {
        const i = root.pick.indexOf(id)
        root.pick = i >= 0 ? root.pick.filter(x => x !== id) : root.pick.concat([id])
    }

    function cap(s) {
        return s ? s.charAt(0).toUpperCase() + s.slice(1) : ""
    }

    function details(r) {
        if (!r)
            return []
        const out = []
        const has = id => (r.sections ?? []).indexOf(id) >= 0
        if (has("bar"))
            out.push({ icon: "toolbar", label: "Bar edges", value: root.cap(r.barSide ?? "top") + " · " + (r.barItems ?? 0) + " items" })
        if (has("widgets"))
            out.push({ icon: "widgets", label: "Widgets", value: (r.widgets ?? 0) + " on the desktop" })
        if (has("panels")) {
            const bits = []
            if (r.clipboardStyle) bits.push(root.cap(r.clipboardStyle) + " clipboard")
            if (r.notifStyle) bits.push(root.cap(r.notifStyle) + " popups")
            out.push({ icon: "view_carousel", label: "Panel styles", value: bits.length ? bits.join(" · ") : "Defaults" })
        }
        if (has("lockscreen"))
            out.push({ icon: "lock", label: "Lock screen", value: root.cap(r.lockLayout ?? "") || "Default" })
        return out
    }

    function when(iso) {
        if (!iso)
            return ""
        const d = new Date(iso)
        if (d.toDateString() === new Date().toDateString())
            return "today " + Qt.formatTime(d, "hh:mm")
        return Qt.formatDate(d, "d MMM yyyy")
    }

    function status(l) {
        if (!l)
            return ""
        if (l.builtin)
            return (l.current ? "In use · " : "") + (l.about || "Comes with Nebula")
        if (l.current && l.modified)
            return "In use · edited since you saved it " + root.when(l.saved)
        return (l.current ? "In use · saved " : "Saved ") + root.when(l.saved)
    }

    Component.onCompleted: root.refresh()

    Process {
        id: listProc
        command: [root.cli, "layout", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    root.layouts = d.layouts ?? []
                    root.dir = d.dir ?? ""
                    root.canUndo = !!d.canUndo
                } catch (e) {
                    root.layouts = []
                }
                root.wantedId = ""
            }
        }
    }

    Process {
        id: actProc
        property string message: ""
        stdout: StdioCollector {}
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            root.busyId = ""
            const err = actErr.text.trim().split("\n").pop().replace(/^\[nebula\]\s*/, "")
            root.say(code === 0 ? actProc.message : (err || "Something went wrong"))
            root.refresh()
        }
    }

    Timer {
        id: settingsSettled
        interval: 600
        onTriggered: if (!actProc.running) root.refresh()
    }

    Connections {
        target: ServiceLayouts
        function onBusyChanged() { if (!ServiceLayouts.busy && !ServiceLayouts.moving && root.refreshPending) root.refresh() }
        function onMovingChanged() { if (!ServiceLayouts.busy && !ServiceLayouts.moving && root.refreshPending) root.refresh() }
    }

    Connections {
        target: SettingsConfig
        function onBarChanged() { settingsSettled.restart() }
        function onWidgetsChanged() { settingsSettled.restart() }
        function onDashboardChanged() { settingsSettled.restart() }
        function onLockscreenChanged() { settingsSettled.restart() }
        function onGeneralChanged() { settingsSettled.restart() }
    }

    Timer {
        id: toastTimer
        interval: 4000
        onTriggered: {
            root.toast = ""
            root.armedDelete = ""
        }
    }

    P.FileDialog {
        id: importPicker
        title: "Import a Nebula layout"
        nameFilters: ["Nebula layouts (*.json)"]
        onAccepted: {
            GlobalStates.fileDialogOpen = false
            root.run(["import", Paths.fromUrl(importPicker.file)], "Layout imported")
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    component Toast: CustomText {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.bottomMargin: 6
        visible: root.toast !== ""
        content: root.toast
        size: 12
        weight: 600
        wrapMode: Text.WordWrap
        customColor: Colors.primary
    }

    StageView {
        id: stages

        StagePage {
            stageId: "front"

            StageCard {
                first: true
                icon: "dashboard_customize"
                title: "Saved layouts"
                subtitle: root.toast !== "" ? root.toast
                    : root.edited ? root.current.name + " is in use, edited since you saved it"
                    : root.current && !root.current.builtin ? root.current.name + " is in use"
                    : root.saved.length > 0 ? "None of these is in use" : "None yet"

                controls: [
                    M3Button {
                        visible: root.edited
                        variant: "tonal"
                        icon: "undo"
                        label: "Revert"
                        onClicked: root.apply(root.current)
                    },
                    M3Button {
                        visible: root.edited
                        icon: "save"
                        label: "Update"
                        onClicked: root.update(root.current)
                    }
                ]

                Repeater {
                    model: root.saved.length

                    LayoutRow {
                        id: savedRow
                        required property int index
                        entry: root.saved[savedRow.index] ?? null
                        subtitle: root.brief(savedRow.entry)
                        on: root.inUse(savedRow.entry)
                        onPicked: root.apply(savedRow.entry)
                        onClicked: root.openLayout(savedRow.entry, savedRow)
                    }
                }

                StageRow {
                    id: saveRow
                    title: "Save what I have now"
                    subtitle: "Name it, then experiment freely"
                    target: "save"
                    chevron: false

                    M3Button {
                        variant: "tonal"
                        icon: "add"
                        label: "Save"
                        onClicked: saveRow.activate()
                    }
                }
            }

            StageCard {
                visible: root.ready.length > 0
                icon: "auto_awesome_mosaic"
                title: "Ready-made"
                subtitle: root.current && root.current.builtin ? root.current.name + " is in use"
                    : root.ready.length === 1 ? "1 that comes with Nebula" : root.ready.length + " that come with Nebula"

                Repeater {
                    model: root.ready.length

                    LayoutRow {
                        id: readyRow
                        required property int index
                        entry: root.ready[readyRow.index] ?? null
                        subtitle: root.brief(readyRow.entry)
                        on: root.inUse(readyRow.entry)
                        onPicked: root.apply(readyRow.entry)
                        onClicked: root.openLayout(readyRow.entry, readyRow)
                    }
                }
            }

            StageGap { slim: true }

            StageRow {
                visible: root.canUndo
                icon: "history"
                title: "Your previous layout was kept"
                subtitle: "Go back to how things were before you loaded one"

                M3Button {
                    variant: "tonal"
                    icon: "undo"
                    label: "Undo"
                    onClicked: root.runLayout(["undo"], "Previous layout restored")
                }
            }

            StageSwitchRow {
                icon: "animation"
                title: "Animate layout changes"
                subtitle: ServiceLayouts.animate ? "Items fly to their new places" : "Layouts swap instantly"
                checked: ServiceLayouts.animate
                onToggled: on => root.setMotion(on)
            }

            StageRow {
                icon: "upload_file"
                title: "Import a layout"
                subtitle: "A .json file someone shared"
                clickable: true
                onClicked: root.pickFile()

                M3Button {
                    variant: "tonal"
                    icon: "upload_file"
                    label: "Choose file"
                    onClicked: root.pickFile()
                }
            }

            StageNavRow {
                icon: "folder_open"
                title: "Open the layouts folder"
                subtitle: root.prettyDir
                onClicked: Quickshell.execDetached(["xdg-open", root.dir])
            }

            StageNote {
                icon: "keyboard"
                keys: [{ keys: "SUPER + ALT + ]", text: "next layout" }, { keys: "SUPER + ALT + [", text: "previous" }]
            }
        }

        StageLazy {
            stageId: "layout"

            StagePage {
                stageId: "layout"
                title: root.selected ? root.selected.name : ""
                aside: root.selected && root.selected.current ? "In use" : ""

                Toast {}

                StageHero {
                    tone: root.selected && root.selected.current ? "primary" : "plain"
                    icon: "dashboard_customize"
                    title: root.selected ? root.selected.name : ""
                    subtitle: root.status(root.selected)

                    M3Button {
                        visible: !!root.selected && (!root.selected.current || !!root.selected.modified)
                        icon: root.busyId === root.selectedId ? "hourglass_top" : root.selected && root.selected.modified ? "undo" : "check"
                        label: root.selected && root.selected.modified ? "Revert" : "Switch to this"
                        onClicked: root.apply(root.selected)
                    }

                    M3Button {
                        visible: !!root.selected && !!root.selected.current && !!root.selected.modified
                        icon: "save"
                        label: "Update"
                        onClicked: root.update(root.selected)
                    }
                }

                StageNote {
                    visible: !!root.selected && !root.selected.current
                    icon: "undo"
                    content: "Switching keeps what you have now as the undo point, so you can come back in one click."
                }

                StageHeading { text: "What it restores" }

                Repeater {
                    model: root.details(root.selected)

                    StageRow {
                        required property var modelData
                        icon: modelData.icon
                        title: modelData.label
                        value: modelData.value
                    }
                }

                StageGap {}

                StageNavRow {
                    icon: "ios_share"
                    title: "Export"
                    subtitle: "Copies the layout file to Downloads"
                    onClicked: root.run(["export", root.selectedId, Paths.home + "/Downloads"], "Copied to Downloads")
                }

                StageRow {
                    visible: !!root.selected && !root.selected.builtin
                    danger: true
                    clickable: true
                    icon: root.armedDelete === root.selectedId ? "delete_forever" : "delete"
                    title: root.armedDelete === root.selectedId ? "Click again to delete" : "Delete"
                    subtitle: "Removes the saved file; what you have now stays"
                    onClicked: {
                        if (!root.selected)
                            return
                        if (root.armedDelete !== root.selectedId) {
                            root.armedDelete = root.selectedId
                            toastTimer.restart()
                            return
                        }
                        const name = root.selected.name
                        root.armedDelete = ""
                        root.run(["delete", root.selectedId], "Deleted “" + name + "”")
                        stages.back()
                    }
                }
            }
        }

        StagePage {
            stageId: "save"
            title: "Save as new"

            StageFieldRow {
                id: nameField
                icon: "edit"
                title: "Name"
                subtitle: root.clash ? "“" + root.clash.name + "” already exists. Saving replaces it." : "e.g. Work, Gaming, Minimal"
                fieldWidth: 240
                placeholder: "Layout name"
            }

            StageHeading { text: "Include" }

            Repeater {
                model: root.sectionMeta

                StageSwitchRow {
                    required property var modelData
                    icon: modelData.icon
                    title: modelData.label
                    subtitle: modelData.hint
                    checked: root.pick.indexOf(modelData.id) >= 0
                    onToggled: root.togglePick(modelData.id)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 12
                spacing: 8

                Item { Layout.fillWidth: true }

                M3Button {
                    variant: "outlined"
                    label: "Cancel"
                    onClicked: stages.back()
                }

                M3Button {
                    icon: root.clash ? "sync_alt" : "save"
                    label: root.clash ? "Replace" : "Save layout"
                    enabledButton: root.typedName !== "" && root.pick.length > 0
                    onClicked: {
                        if (root.typedName === "" || root.pick.length === 0)
                            return
                        root.run(["save", root.typedName, "--only", root.pick.join(",")],
                                 (root.clash ? "Replaced “" : "Saved “") + root.typedName + "”")
                        nameField.clear()
                        stages.back()
                    }
                }
            }
        }
    }
}
