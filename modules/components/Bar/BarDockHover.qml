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

    function entered(appEntry, item) {
        const b = dock.block
        if (b.editing || !appEntry)
            return
        dock.leaveTimer.stop()
        if (b.panelKind === "dockMenu" || b.clickedKind !== "")
            return
        if (appEntry.toplevels.length === 0) {
            if (b.panelKind === "dockPreview")
                b.hoverKind = ""
            return
        }
        dock.appId = appEntry.appId ?? ""
        if (b.panelKind === "dockPreview") {
            b.sourceFrom(item)
            b.hoverKind = "dockPreview"
            return
        }
        b.hoverOpen("dockPreview", item)
    }

    function exited() {
        if (dock.block.panelKind === "dockPreview")
            dock.leaveTimer.restart()
    }

    function menu(appEntry, item) {
        const b = dock.block
        if (b.editing || !appEntry)
            return
        dock.leaveTimer.stop()
        if (b.panelKind === "dockMenu" && dock.appId === (appEntry.appId ?? "")) {
            b.closePanel()
            return
        }
        dock.appId = appEntry.appId ?? ""
        if (b.panelKind === "dockPreview" || b.panelKind === "dockMenu") {
            b.sourceFrom(item)
            b.clickedKind = "dockMenu"
            return
        }
        b.beginOpen("dockMenu", item, true)
    }

    readonly property Timer leaveTimer: Timer {
        interval: 140
        onTriggered: {
            if (dock.block.panelKind === "dockPreview" && !dock.hover.hovered)
                dock.block.hoverKind = ""
        }
    }
}
