pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

Item {
    id: chrome
    anchors.fill: parent

    property QtObject editor: null
    property var surfaces: []
    readonly property Item surfTop: chrome.surfaces.find(s => s && s.edge === "top") ?? null
    readonly property Item surfBottom: chrome.surfaces.find(s => s && s.edge === "bottom") ?? null
    readonly property Item surfLeft: chrome.surfaces.find(s => s && s.edge === "left") ?? null
    readonly property Item surfRight: chrome.surfaces.find(s => s && s.edge === "right") ?? null
    readonly property real insetLeft: chrome.surfLeft && chrome.surfLeft.visible && chrome.surfLeft.present ? chrome.surfLeft.thickness : 0
    readonly property real insetRight: chrome.surfRight && chrome.surfRight.visible && chrome.surfRight.present ? chrome.surfRight.thickness : 0
    property bool editing: false
    property bool previewRight: true

    readonly property string sel: chrome.editor ? chrome.editor.selectedItem : ""
    readonly property string selBlock: chrome.editor ? chrome.editor.selectedBlock : ""
    readonly property bool dragging: chrome.editor !== null && chrome.editor.mode !== ""
    readonly property bool stage: chrome.editor !== null && chrome.editor.panelStage
    readonly property bool drawerShown: chrome.editor !== null && chrome.editor.drawerMode !== ""

    property bool shelfOpen: false
    property rect shelfFrom: Qt.rect(0, 0, 0, 0)
    property string pop: ""
    property real t: 0

    visible: chrome.t > 0.01
    opacity: EditSession.peek ? 0 : 1
    Behavior on opacity { EffectsAnim { speed: "fast" } }
    Behavior on t { SpatialAnim { speed: "default" } }

    onEditingChanged: {
        chrome.t = chrome.editing ? 1 : 0
        chrome.shelfOpen = false
        chrome.resetArmed = false
        chrome.pop = ""
        if (chrome.editing) Qt.callLater(chrome.takeOpenAdd)
    }

    onShelfOpenChanged: if (chrome.shelfOpen) chrome.shelfFrom = surface.rect

    function takeOpenAdd() {
        if (!chrome.editing || GlobalStates.editOpenAdd !== "parts")
            return
        GlobalStates.editOpenAdd = ""
        chrome.pop = ""
        if (chrome.editor) {
            chrome.editor.drawerMode = ""
            chrome.editor.panelStage = false
        }
        chrome.shelfOpen = true
    }

    Connections {
        target: GlobalStates
        function onEditOpenAddChanged() { chrome.takeOpenAdd() }
    }
    onSelChanged: {
        chrome.pop = ""
        if (chrome.sel !== "")
            chrome.locate()
    }
    onSelBlockChanged: {
        chrome.pop = ""
        if (chrome.selBlock !== "")
            chrome.locateBlock()
    }

    readonly property rect shelfRect: shelf.visible ? Qt.rect(shelf.x, shelf.y, shelf.width, shelf.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect surfaceRect: surface.rect

    function closeOverlays() {
        if (GlobalStates.editKeysOpen) { GlobalStates.editKeysOpen = false; return true }
        return homePane.row.closeAll()
    }

    function closeAll() {
        if (chrome.closeOverlays()) return true
        if (chrome.pop !== "") { chrome.pop = chrome.pop === "corners" ? "block" : ""; return true }
        if (lanes.popSurf !== null) { lanes.closePop(); return true }
        if (chrome.resetArmed) { chrome.resetArmed = false; return true }
        if (chrome.shelfOpen) { chrome.shelfOpen = false; return true }
        if (chrome.editor && chrome.editor.drawerMode !== "") { chrome.editor.drawerMode = ""; return true }
        if (chrome.stage) { chrome.editor.panelStage = false; return true }
        return false
    }

    readonly property var panelList: [
        { item: "clock",         kind: "calendar",      label: "Calendar",      icon: "calendar_month" },
        { item: "weather",       kind: "weather",       label: "Weather",       icon: "partly_cloudy_day" },
        { item: "notifications", kind: "notifications", label: "Notifications", icon: "notifications" },
        { item: "dashboard",     kind: "dashboard",     label: "Dashboard",     icon: "space_dashboard" },
        { item: "launcher",      kind: "launcher",      label: "Apps",          icon: "apps" },
        { item: "wallpaper",     kind: "wallpaper",     label: "Wallpaper",     icon: "wallpaper" },
        { item: "clipboard",     kind: "clipboard",     label: "Clipboard",     icon: "content_paste" },
        { item: "popups",        kind: "notifPopup",    label: "Popups",        icon: "notifications_active" },
        { item: "osd",           kind: "osd",           label: "OSD",           icon: "volume_up" }
    ]

    function panelOf(id) {
        const k = BarLayout.panelFor(id)
        if (k !== "")
            return chrome.panelList.find(p => p.kind === k) ?? null
        const base = id ? BarLayout.baseId(id) : ""
        return chrome.panelList.find(p => p.item === base && (p.kind === "notifPopup" || p.kind === "osd")) ?? null
    }

    function toggleOptsOf(id) {
        const e = id && id.indexOf("dash:") !== 0 ? BarLayout.entry(id) : null
        return e && e.options ? e.options.filter(o => o.type === "toggle" && o.key !== "showLabel") : []
    }

    function blockOfItem(id) {
        return BarLayout.allBlocks.find(b => b.id !== "__sys" && b.items.indexOf(id) >= 0) ?? null
    }

    function hostOf(p) {
        const placed = id => id !== "" && BarLayout.isPlaced(id)
        switch (p.kind) {
        case "calendar":
        case "weather":
        case "notifications":
        case "dashboard":
            return placed(p.item) ? { type: "item", item: p.item } : { type: "none", item: "" }
        case "launcher":
        case "wallpaper":
        case "clipboard": {
            if (BarLayout.opensCentred(p.kind))
                return { type: "center", item: "" }
            return BarLayout.panelItemHost(p.kind) ? { type: "item", item: p.item || p.kind } : { type: "sys", item: "" }
        }
        case "notifPopup":
            return BarLayout.popupHostItem !== "" ? { type: "item", item: BarLayout.popupHostItem } : { type: "none", item: "" }
        case "osd":
            return BarLayout.osdHostItem !== "" ? { type: "item", item: BarLayout.osdHostItem } : { type: "sys", item: "" }
        }
        return { type: "none", item: "" }
    }

    function hostText(p) {
        const h = chrome.hostOf(p)
        const name = id => {
            const e = BarLayout.entry(id)
            return e ? e.label : id
        }
        switch (h.type) {
        case "item": return h.item === p.item || BarLayout.baseId(h.item) === p.item
            ? "From its " + name(p.item) + " item" : "From the " + name(h.item) + " item"
        case "sys": return "Centre of the " + BarLayout.sysEdge + " edge"
        case "center": return "Centre of the screen"
        case "icons": return "Over the app's dock icon"
        case "corner": return "Screen corner"
        }
        return "Its " + name(p.item) + " item isn't placed"
    }

    function dragItemOf(p) {
        return p.item
    }

    function startPinDrag(p, mx, my, w) {
        const item = chrome.dragItemOf(p)
        const blk = chrome.blockOfItem(item)
        chrome.editor.beginItem(item, blk ? blk.id : "", blk ? blk.items.indexOf(item) : -1, w)
        chrome.editor.update(mx, my)
    }

    function finishPinDrag(p) {
        const e = chrome.editor
        const landed = e.dropBlock !== "" && !e.overDrawer
        e.finish()
        if (!landed)
            return
        if (p.kind === "launcher")
            BarLayout.setOption("launcher", "position", "item")
        else if (p.kind === "wallpaper" || p.kind === "clipboard")
            BarLayout.setOption(p.item, "place", "dock")
    }

    function openRects() {
        const out = []
        for (const s of chrome.surfaces) {
            if (!s || !s.visible)
                continue
            for (const blk of s.visibleBlocks)
                if (blk.tabH > blk.barH + 1)
                    out.push(s.tabRect(blk))
        }
        return out
    }

    function toolRects() {
        return surface.shown && chrome.surfMode !== "home" ? [surface.rect] : []
    }

    function openStage(itemId) {
        if (!chrome.editor) return
        chrome.shelfOpen = false
        chrome.pop = ""
        chrome.editor.drawerMode = ""
        chrome.editor.selectedItem = itemId
        chrome.editor.panelStage = true
    }

    function openOptions() {
        if (!chrome.editor)
            return
        chrome.editor.drawerFrom = surface.rect
        chrome.editor.drawerMode = "options"
    }

    function deselect() {
        chrome.pop = ""
        if (!chrome.editor)
            return
        chrome.editor.selectedItem = ""
        chrome.editor.selectedBlock = ""
    }

    function removeItem() {
        const id = chrome.sel
        chrome.editor.selectedItem = ""
        Qt.callLater(() => BarLayout.hideItem(id))
    }

    function removeBlock() {
        const id = chrome.selBlock
        chrome.editor.selectedBlock = ""
        Qt.callLater(() => BarLayout.removeBlock(id))
    }

    function toggleShelf() {
        chrome.pop = ""
        if (chrome.editor) {
            chrome.editor.drawerMode = ""
            chrome.editor.panelStage = false
        }
        chrome.shelfOpen = !chrome.shelfOpen
    }

    function capAction(key) {
        const e = chrome.editor
        if (key === "panels") {
            if (chrome.stage) {
                e.panelStage = false
                return
            }
            const own = chrome.panelOf(chrome.sel)
            const first = chrome.panelList.find(p => BarLayout.isPlaced(p.item) || p.kind === "wallpaper" || p.kind === "launcher" || p.kind === "clipboard")
            chrome.openStage(own ? chrome.sel : first ? first.item : "wallpaper")
        } else if (key === "edges") {
            if (!e) return
            if (e.drawerMode === "settings") {
                e.drawerMode = ""
                return
            }
            e.panelStage = false
            e.selectedItem = ""
            e.drawerFrom = surface.rect
            e.drawerMode = "settings"
        }
    }

    readonly property var tints: [
        { value: "none",        label: "None" },
        { value: "primary",     label: "Primary" },
        { value: "secondary",   label: "Secondary" },
        { value: "tertiary",    label: "Tertiary" },
        { value: "surfaceText", label: "Neutral" }
    ]

    function undo() { EditSession.undo() }
    function redo() { EditSession.redo() }

    readonly property Item floor: chrome.surfBottom && chrome.surfBottom.visible && chrome.surfBottom.present ? chrome.surfBottom : null
    readonly property real dockTop: chrome.floor ? chrome.floor.bandRect.y : chrome.height
    readonly property real homeTopY: chrome.surfTop && chrome.surfTop.visible && chrome.surfTop.present
        ? chrome.surfTop.thickness + (chrome.topGrips ? 46 : 16)
        : chrome.surfTop && chrome.surfTop.visible ? 56 : 20
    readonly property bool lowered: !(chrome.bottomBusy && !chrome.topBusy)
    readonly property real homeW: homePane.implicitWidth
    readonly property real homeX: (chrome.width - chrome.homeW) / 2 + chrome.capShift
    readonly property real homeY: chrome.lowered ? chrome.dockTop - 56 - 52 : chrome.homeTopY

    function avoidCap(x, w, y, h) {
        const cx = chrome.homeX
        const cw = chrome.homeW
        const cy = chrome.homeY
        const lo = 12
        const hi = chrome.height - h - 12
        let out = Math.max(lo, Math.min(hi, y))
        if (x + w <= cx - 8 || x >= cx + cw + 8)
            return out
        if (out < cy + 56 + 12 && out + h > cy - 12)
            out = chrome.lowered ? Math.min(out, cy - h - 12) : Math.max(out, cy + 56 + 12)
        return Math.max(lo, Math.min(hi, out))
    }

    readonly property real cardTop: chrome.lowered ? chrome.homeTopY : chrome.homeTopY + 56 + 14

    function besideX(w) {
        const r = surface.rect
        const lo = chrome.insetLeft + 12
        const hi = chrome.width - chrome.insetRight - w - 12
        if (chrome.selEdge === "left")
            return Math.max(lo, Math.min(hi, r.x))
        if (chrome.selEdge === "right")
            return Math.max(lo, Math.min(hi, r.x + r.width - w))
        return Math.max(lo, Math.min(hi, r.x + r.width / 2 - w / 2))
    }

    function besideY(w, h) {
        const r = surface.rect
        const y = chrome.selEdge === "bottom" ? r.y + r.height - h : r.y
        return Math.max(12, Math.min(chrome.height - h - 12, y))
    }

    property rect selRect: Qt.rect(0, 0, 0, 0)
    property string selEdge: "top"
    property bool selFound: false

    function locate() {
        const id = chrome.sel
        for (const surf of chrome.surfaces) {
            if (!surf || !surf.visible) continue
            for (const b of surf.visibleBlocks) {
                if (!b.hasItem(id)) continue
                const it = b.itemFor(id)
                if (!it) continue
                chrome.selRect = it.mapToItem(chrome, 0, 0, it.width, it.height)
                chrome.selEdge = surf.side
                chrome.selFound = true
                return
            }
        }
        chrome.selFound = false
    }

    Timer {
        interval: 60
        repeat: true
        running: chrome.editing && chrome.sel !== ""
        triggeredOnStart: true
        onTriggered: chrome.locate()
    }

    property rect blockRect: Qt.rect(0, 0, 0, 0)
    property string blockEdge: "top"
    property bool blockFound: false

    function locateBlock() {
        for (const surf of chrome.surfaces) {
            if (!surf || !surf.visible) continue
            const b = surf.visibleBlocks.find(v => v.blockId === chrome.selBlock)
            if (!b) continue
            chrome.blockRect = b.mapToItem(chrome, 0, 0, b.width, b.barH)
            chrome.blockEdge = surf.side
            chrome.blockFound = true
            return
        }
        chrome.blockFound = false
    }

    Timer {
        interval: 60
        repeat: true
        running: chrome.editing && chrome.selBlock !== ""
        triggeredOnStart: true
        onTriggered: chrome.locateBlock()
    }

    function addTarget(id) {
        const real = BarLayout.allBlocks.filter(b => b.id !== "__sys")
        if (chrome.selBlock !== "") {
            const blk = real.find(b => b.id === chrome.selBlock)
            if (blk)
                return { block: blk.id, index: blk.items.length }
        }
        if (chrome.sel !== "") {
            const own = real.find(b => b.items.indexOf(chrome.sel) >= 0)
            if (own)
                return { block: own.id, index: own.items.indexOf(chrome.sel) + 1 }
        }
        const entry = BarLayout.entry(id)
        const dockish = !!entry && entry.id.indexOf("dock") === 0
        const onEdge = real.filter(b => b.edge === (dockish ? "bottom" : "top"))
        const blocks = onEdge.length > 0 ? onEdge : real
        const pref = blocks.find(b => b.anchor === "right") ?? blocks.find(b => b.anchor === "center") ?? blocks[0]
        return pref ? { block: pref.id, index: pref.items.length } : null
    }

    function addItem(id) {
        const tgt = chrome.addTarget(id)
        if (!tgt) return
        Qt.callLater(() => {
            BarLayout.moveItem(id, tgt.block, tgt.index)
            if (chrome.editor && (!BarLayout.entry(id) || !BarLayout.entry(id).multi))
                chrome.editor.selectedItem = id
        })
    }

    BarEditItemInfo {
        id: itemInfo
        sel: chrome.sel
        panel: chrome.panelOf(chrome.sel)
    }

    BarEditBlockInfo {
        id: blockInfo
        block: chrome.selBlock
    }

    readonly property bool itemShown: chrome.editing && itemInfo.entry !== null && chrome.selFound && !chrome.stage
    readonly property bool blockShown: chrome.editing && !chrome.itemShown && chrome.selBlock !== "" && chrome.blockFound && !chrome.stage
    readonly property string surfMode: chrome.itemShown ? (chrome.pop === "style" && itemInfo.styleSpec !== null ? "style" : "item")
        : chrome.blockShown ? (chrome.pop === "tint" ? "tint"
            : chrome.pop === "block" ? "blockMore"
            : chrome.pop === "corners" && !blockInfo.split ? "corners" : "block")
        : "home"

    function beside(r, edge, w, h, gap) {
        let x = r.x + r.width / 2 - w / 2
        let y = edge === "bottom" ? r.y - h - gap : r.y + r.height + gap
        let side = edge === "bottom" ? "bottom" : "top"
        let at = r.x + r.width / 2
        if (edge === "left" || edge === "right") {
            x = edge === "left" ? r.x + r.width + gap : r.x - w - gap
            y = r.y + r.height / 2 - h / 2
            side = edge
            at = r.y + r.height / 2
        }
        const cx = Math.max(chrome.insetLeft + 12, Math.min(chrome.width - chrome.insetRight - w - 12, x))
        const cy = Math.max(12, Math.min(chrome.height - h - 12, y))
        const faces = edge === "bottom" ? cy + h <= r.y - 4
            : edge === "top" ? cy >= r.y + r.height + 4
            : edge === "left" ? cx >= r.x + r.width + 4 : cx + w <= r.x - 4
        return { x: cx, y: cy, side: faces ? side : "", at: at }
    }

    readonly property var surfGoal: {
        const m = chrome.surfMode
        const w = surface.paneW
        const h = surface.paneH
        if (m === "home")
            return { x: chrome.homeX, y: chrome.homeY, side: "", at: 0 }
        if (m === "item" || m === "style")
            return chrome.beside(chrome.selRect, chrome.selEdge, w, h, 16)
        return chrome.beside(chrome.blockRect, chrome.blockEdge, w, h, 42)
    }

    readonly property rect dockRect: {
        chrome.editing
        const f = chrome.floor
        if (!f)
            return Qt.rect(0, 0, 0, 0)
        let l = 1e9
        let r = -1e9
        let top = 1e9
        for (const blk of f.visibleBlocks) {
            const q = blk.mapToItem(chrome, 0, 0, blk.width, blk.height)
            l = Math.min(l, q.x)
            r = Math.max(r, q.x + q.width)
            top = Math.min(top, q.y)
        }
        return l < r ? Qt.rect(l, top, r - l, 0) : Qt.rect(0, 0, 0, 0)
    }
    readonly property rect surfOrigin: {
        const d = chrome.dockRect
        if (d.width > 0 && chrome.lowered) {
            const w = Math.min(chrome.homeW, d.width)
            return Qt.rect(d.x + d.width / 2 - w / 2, d.y - 4, w, 4)
        }
        const w = chrome.homeW * 0.6
        return Qt.rect((chrome.width - w) / 2, chrome.homeY + (chrome.lowered ? 52 : 0), w, 4)
    }

    BarEdgeLanes {
        id: lanes
        host: chrome
    }

    BarEditPins {
        id: pins
        host: chrome
    }

    MouseArea {
        anchors.fill: parent
        visible: homePane.row.moreOpen
        onClicked: {
            homePane.row.moreOpen = false
            chrome.resetArmed = false
        }
    }

    EditSurface {
        id: surface
        anchors.fill: parent
        z: 2
        open: chrome.editing
        mode: chrome.surfMode
        hidden: chrome.dragging || chrome.drawerShown || chrome.shelfOpen
        origin: chrome.surfOrigin
        goalX: chrome.surfGoal.x
        goalY: chrome.surfGoal.y
        notchSide: chrome.surfGoal.side
        notchAt: chrome.surfGoal.at

        BarEditPaneHome {
            id: homePane
            host: chrome
        }
        BarEditPaneItem {
            host: chrome
            info: itemInfo
        }
        BarEditPaneStyle {
            host: chrome
            info: itemInfo
        }
        BarEditPaneBlock {
            host: chrome
            info: blockInfo
        }
        BarEditPaneTint {
            host: chrome
            info: blockInfo
        }
        BarEditPaneBlockMore {
            host: chrome
            info: blockInfo
        }
        BarEditPaneCorners {
            host: chrome
            info: blockInfo
        }
    }

    readonly property bool homeSettled: chrome.surfMode === "home" && surface.settled && !surface.hidden

    EditHistoryCard {
        z: 5
        open: homePane.row.historyOpen && chrome.editing && chrome.surfMode === "home"
        x: Math.max(12, Math.min(chrome.width - width - 12, surface.rect.x + surface.rect.width / 2 - width / 2))
        y: chrome.lowered ? surface.rect.y - height - 10 : surface.rect.y + surface.rect.height + 10
        onPicked: homePane.row.historyOpen = false
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: altHint
        z: 3
        readonly property bool shown: chrome.editing && chrome.homeSettled && !chrome.stage
            && !homePane.row.moreOpen && !homePane.row.historyOpen
        opacity: altHint.shown && altHint.x > chrome.insetLeft + 12 ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { EffectsAnim { speed: "fast" } }
        x: chrome.homeX - width - 12
        y: chrome.homeY + (56 - height) / 2
        width: altRow.implicitWidth + 24
        height: 34
        radius: 17
        color: Colors.surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colors.outline, 0.18)

        Row {
            id: altRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                width: altKey.implicitWidth + 12
                height: 20
                radius: 6
                color: Colors.surfaceContainerHighest

                CustomText {
                    id: altKey
                    anchors.centerIn: parent
                    content: "Alt"
                    size: 11
                    weight: 600
                }
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "Hold to see every gap"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }

    EditMoreMenu {
        z: 6
        open: homePane.row.moreOpen && chrome.editing && chrome.surfMode === "home"
        x: Math.max(12, Math.min(chrome.width - width - 12, surface.rect.x + homePane.row.x + homePane.row.moreX - width / 2))
        y: chrome.lowered ? surface.rect.y - height - 10 : surface.rect.y + surface.rect.height + 10
        armed: chrome.resetArmed ? "reset" : ""
        entries: [
            { key: "keys", icon: "keyboard", label: "Keys and shortcuts", keys: "?" },
            { key: "peek", icon: "visibility", label: "Peek at the result", keys: "hold Space", hold: true },
            { key: "settings", icon: "tune", label: "Bar settings", external: true },
            { key: "reset", icon: "restart_alt", label: "Reset layout", sub: "Puts the default bar back · asks first",
              armedLabel: "Press again to reset the bar", danger: true, divider: true }
        ]
        onPicked: key => {
            if (key === "keys") {
                homePane.row.moreOpen = false
                GlobalStates.editKeysOpen = !GlobalStates.editKeysOpen
            } else if (key === "settings") {
                homePane.row.moreOpen = false
                GlobalStates.closeEdit()
                GlobalStates.settingsPage = 9
                GlobalStates.settingsOpen = true
            } else if (key === "reset") {
                if (!chrome.resetArmed) {
                    chrome.resetArmed = true
                    resetDisarm.restart()
                    return
                }
                chrome.resetArmed = false
                resetDisarm.stop()
                homePane.row.moreOpen = false
                chrome.deselect()
                BarLayout.reset()
            }
        }
    }

    EditFirstTip {
        z: 4
        allowed: chrome.editing && chrome.homeSettled && chrome.sel === "" && chrome.selBlock === ""
            && !chrome.stage && !homePane.row.historyOpen && !homePane.row.moreOpen
        x: Math.max(12, Math.min(chrome.width - width - 12, chrome.homeX + chrome.homeW / 2 - width / 2))
        y: chrome.lowered ? chrome.homeY - height - 14 : chrome.homeY + 56 + 14
    }

    property bool resetArmed: false

    Timer {
        id: resetDisarm
        interval: 3500
        onTriggered: chrome.resetArmed = false
    }

    property bool bottomBusy: false
    property bool topBusy: false
    property bool topGrips: false
    property string stageSide: ""
    property real stageRoom: 1e9
    property bool stageHold: false

    function placeStage() {
        if (!chrome.stage) {
            chrome.stageSide = ""
            chrome.stageRoom = 1e9
            chrome.stageHold = false
            return
        }
        let l = 1e9
        let r = -1e9
        const closing = []
        for (const s of chrome.surfaces) {
            if (!s || !s.visible)
                continue
            for (const blk of s.visibleBlocks) {
                if (blk.shownKind !== "") {
                    const q = s.tabGoalRect(blk)
                    l = Math.min(l, q.x)
                    r = Math.max(r, q.x + q.width)
                } else if (blk.tabOpen) {
                    closing.push(s.tabRect(blk))
                }
            }
        }
        let side = chrome.stageSide
        let room = 1e9
        if (l < r) {
            const roomL = l - chrome.insetLeft - 32
            const roomR = chrome.width - chrome.insetRight - r - 32
            if (side === "")
                side = stageCard.defaultLeft ? "left" : "right"
            if ((side === "left" ? roomL : roomR) < stageCard.maxW)
                side = roomL >= roomR ? "left" : "right"
            room = side === "left" ? roomL : roomR
        }
        if (side !== chrome.stageSide)
            chrome.stageSide = side
        if (Math.abs(room - chrome.stageRoom) > 1)
            chrome.stageRoom = room
        const w = Math.min(stageCard.maxW, Math.max(stageCard.minW, room))
        const left = side !== "" ? side === "left" : stageCard.defaultLeft
        const cx = left ? chrome.insetLeft + 16 : chrome.width - w - chrome.insetRight - 16
        const hold = closing.some(q => q.width > 0 && q.x < cx + w && q.x + q.width > cx && q.y < stageCard.y + stageCard.height && q.y + q.height > stageCard.y)
        if (hold !== chrome.stageHold)
            chrome.stageHold = hold
    }
    property real capShiftTarget: 0
    property real capShift: chrome.capShiftTarget
    Behavior on capShift { SpatialAnim { speed: "move" } }

    function freeShift(rects, w, y) {
        const lane = rects.filter(r => r.width > 0 && r.y < y + 68 && r.y + r.height > y - 12)
                          .map(r => ({ l: r.x - 12, r: r.x + r.width + 12 }))
                          .sort((a, b) => a.l - b.l)
        const gaps = []
        let cur = 12
        for (const b of lane) {
            if (b.l > cur)
                gaps.push({ l: cur, r: b.l })
            cur = Math.max(cur, b.r)
        }
        if (chrome.width - 12 > cur)
            gaps.push({ l: cur, r: chrome.width - 12 })
        const centre = (chrome.width - w) / 2
        let best = null
        for (const g of gaps) {
            if (g.r - g.l < w)
                continue
            const x = Math.max(g.l, Math.min(g.r - w, centre))
            if (best === null || Math.abs(x - centre) < Math.abs(best - centre))
                best = x
        }
        return best === null ? 0 : best - centre
    }

    property var openNow: []
    property string openKey: ""

    function placeBeside(card, w, h, anchorY, avoid) {
        const pad = 12
        const top = 12
        const bottom = chrome.height - 12
        const left = chrome.insetLeft + pad
        const right = chrome.width - chrome.insetRight - pad
        const yAt = Math.max(top, Math.min(bottom - h, anchorY))
        const xAt = Math.max(left, Math.min(right - w, card.x + card.width / 2 - w / 2))
        const blocked = (avoid ?? []).concat(chrome.editing && surface.shown ? [surface.rect] : [])
        const hits = (x, y) => blocked.some(r => r.width > 0 && r.height > 0
            && x < r.x + r.width + pad && x + w > r.x - pad && y < r.y + r.height + pad && y + h > r.y - pad)
        const cands = [
            { side: "right", x: card.x + card.width + pad, y: yAt },
            { side: "left", x: card.x - w - pad, y: yAt },
            { side: "below", x: xAt, y: card.y + card.height + pad },
            { side: "above", x: xAt, y: card.y - h - pad }
        ]
        const order = card.x + card.width / 2 > chrome.width / 2 ? [1, 0, 2, 3] : [0, 1, 2, 3]
        const inside = c => c.x >= left && c.x + w <= right && c.y >= top && c.y + h <= bottom
        for (const i of order)
            if (inside(cands[i]) && !hits(cands[i].x, cands[i].y))
                return cands[i]
        for (const i of order)
            if (inside(cands[i]))
                return cands[i]
        return { side: "over", x: Math.max(left, card.x + card.width - w), y: yAt }
    }

    function scanBusy() {
        const rects = chrome.openRects()
        const key = rects.map(r => [Math.round(r.x), Math.round(r.y), Math.round(r.width), Math.round(r.height)].join(",")).join(";")
        if (key !== chrome.openKey) {
            chrome.openKey = key
            chrome.openNow = rects
        }
        const w = chrome.homeW
        const x = (chrome.width - w) / 2
        const bottomY = chrome.dockTop - 56 - 52
        const topY = chrome.surfTop && chrome.surfTop.present ? chrome.surfTop.thickness + 16 : 20
        const hit = (r, y) => r.width > 0 && r.x < x + w + 12 && r.x + r.width > x - 12 && r.y < y + 68 && r.y + r.height > y - 12
        let bottom = false
        let top = false
        let grips = false
        if (chrome.surfTop && chrome.surfTop.visible && chrome.surfTop.present) {
            for (const blk of chrome.surfTop.visibleBlocks) {
                const q = blk.mapToItem(chrome, 0, 0, blk.width, blk.height)
                if (q.x < x + w + 8 && q.x + q.width > x - 8)
                    grips = true
            }
        }
        if (chrome.topGrips !== grips)
            chrome.topGrips = grips
        chrome.placeStage()
        for (const r of rects) {
            if (hit(r, bottomY))
                bottom = true
            if (hit(r, topY))
                top = true
        }
        if (chrome.bottomBusy !== bottom)
            chrome.bottomBusy = bottom
        if (chrome.topBusy !== top)
            chrome.topBusy = top
        const shift = top && bottom ? chrome.freeShift(rects, w, bottomY) : 0
        if (Math.abs(shift - chrome.capShiftTarget) > 1)
            chrome.capShiftTarget = shift
    }

    Timer {
        interval: 120
        repeat: true
        running: chrome.editing
        onTriggered: chrome.scanBusy()
    }

    Connections {
        target: GlobalStates
        function onPanelPreviewChanged() { Qt.callLater(chrome.placeStage) }
        function onLauncherPreviewChanged() { Qt.callLater(chrome.placeStage) }
    }

    BarEditStage {
        id: stageCard
        host: chrome
    }

    function stageSideOpen() {
        if (stageCard.sidePage === "")
            return false
        stageCard.goBack()
        return true
    }

    BarEditShelf {
        id: shelf
        host: chrome
        capsuleItem: surface
        fromRect: chrome.shelfFrom
    }

    EditKeysSheet {
        z: 400
        desktop: false
    }
}
