import QtQuick
import qs.modules.services

QtObject {
    id: dock

    required property Item block
    required property HoverHandler hover

    property string appId: ""
    readonly property var entry: {
        if (dock.appId === "")
            return null
        const want = dock.appId.toLowerCase()
        return ServiceApps.dockModel.find(e => (e.appId ?? "").toLowerCase() === want) ?? null
    }
    readonly property int winCount: dock.entry ? dock.entry.toplevels.length : 0
    readonly property real previewCap: dock.block.vertical ? Math.min(300, dock.block.widthRoom)
        : Math.min(Math.max(dock.block.width, 236), dock.block.widthRoom)
    readonly property real previewWidth: Math.min(300, dock.previewCap)

    onEntryChanged: dock.check()
    onWinCountChanged: dock.check()

    function check() {
        const b = dock.block
        if (b.panelKind === "dockMenu" && !dock.entry)
            b.closePanel()
        else if (b.panelKind === "dockPreview" && dock.winCount === 0)
            b.hoverKind = ""
    }

    function show(id) {
        if (dock.appId === id)
            return
        dock.appId = id
        dock.block.dockSwapped()
    }

    function entered(appEntry, item) {
        const b = dock.block
        if (b.editing || !appEntry)
            return
        dock.leaveTimer.stop()
        if (b.panelKind === "dockMenu" && b.clickedKind === "dockMenu") {
            dock.nextEntry = appEntry
            dock.nextItem = item
            dock.followTimer.restart()
            return
        }
        if (b.clickedKind !== "")
            return
        if (appEntry.toplevels.length === 0) {
            if (b.panelKind === "dockPreview")
                b.hoverKind = ""
            return
        }
        dock.show(appEntry.appId ?? "")
        if (b.panelKind === "dockPreview") {
            b.sourceFrom(item)
            b.hoverKind = "dockPreview"
            return
        }
        b.hoverOpen("dockPreview", item)
    }

    function follow() {
        const b = dock.block
        const id = dock.nextEntry?.appId ?? ""
        if (!dock.nextItem || id === "" || id === dock.appId || b.panelKind !== "dockMenu" || b.clickedKind !== "dockMenu")
            return
        dock.show(id)
        b.sourceFrom(dock.nextItem)
    }

    function exited() {
        dock.followTimer.stop()
        if (dock.block.panelKind === "dockPreview")
            dock.leaveTimer.restart()
    }

    function menu(appEntry, item) {
        const b = dock.block
        if (b.editing || !appEntry)
            return
        dock.leaveTimer.stop()
        dock.followTimer.stop()
        if (b.panelKind === "dockMenu" && dock.appId === (appEntry.appId ?? "")) {
            b.closePanel()
            return
        }
        dock.show(appEntry.appId ?? "")
        if (b.panelKind === "dockPreview" || b.panelKind === "dockMenu") {
            b.sourceFrom(item)
            b.clickedKind = "dockMenu"
            return
        }
        b.beginOpen("dockMenu", item, true)
    }

    property var nextEntry: null
    property Item nextItem: null
    readonly property Timer followTimer: Timer {
        interval: 160
        onTriggered: dock.follow()
    }

    readonly property Timer leaveTimer: Timer {
        interval: 140
        onTriggered: {
            if (dock.block.panelKind === "dockPreview" && !dock.hover.hovered)
                dock.block.hoverKind = ""
        }
    }
}
