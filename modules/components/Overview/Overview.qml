pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Scope {
    id: scope

    property bool everOpened: false

    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() {
            if (GlobalStates.overviewOpen)
                scope.everOpened = true
        }
    }

    GlobalShortcut {
        name: "overview"
        description: "Toggle the workspace manager"
        onPressed: GlobalStates.overviewOpen = !GlobalStates.overviewOpen
    }

    LazyLoader {
        id: loader
        activeAsync: scope.everOpened

        component: PanelWindow {
            id: win

            readonly property bool shouldOpen: GlobalStates.overviewOpen
            property bool shown: false

            visible: win.shown
            color: "transparent"
            anchors { top: true; left: true; right: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "quickshell:overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.shown && !win.closing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            property Region noInput: Region {}
            mask: win.closing ? win.noInput : null

            screen: {
                const name = Hyprland.focusedMonitor?.name ?? ""
                return Quickshell.screens.find(s => s.name === name) ?? null
            }

            readonly property real sw: win.screen ? win.screen.width : win.width
            readonly property real sh: win.screen ? win.screen.height : win.height
            readonly property real u: Math.min(win.sw / 1920, win.sh / 1080)
            readonly property int slotCount: 10

            property int activeWsId: 1
            property int selectedWsId: 1
            property int goId: -1
            property int pickIndex: -1
            property bool closing: false
            property bool spreadOn: false
            property bool snapTiles: true
            property string search: ""
            property bool moveMode: false
            property bool confirmClose: false
            property int renamingId: -1

            property real enter: 0
            property real leave: 0
            property real fade: 0
            property var barShot: null
            property bool barPending: false
            readonly property url barUrl: win.barShot ? win.barShot.url : ""

            onSelectedWsIdChanged: win.pickIndex = -1

            function dropBar() {
                const shot = win.barShot
                win.barShot = null
                if (shot)
                    shot.destroy()
            }

            function grabBar() {
                win.dropBar()
                win.barPending = false
                const bar = ServiceGaps.barItem
                if (!bar || !bar.visible || bar.width <= 0 || (bar.QsWindow.window?.screen?.name ?? "") !== (win.screen?.name ?? ""))
                    return
                win.barPending = bar.grabToImage(result => {
                    win.barShot = result
                    win.barPending = false
                    if (revealGate.running)
                        win.reveal()
                })
            }

            readonly property var accel: [0.3, 0.0, 0.8, 0.15, 1, 1]

            function band(t, a, b) {
                return Math.max(0, Math.min(1, (t - a) / (b - a)))
            }
            function out3(t) {
                return 1 - Math.pow(1 - t, 3)
            }

            readonly property var wsIds: {
                const ids = []
                for (let i = 1; i <= win.slotCount; i++)
                    ids.push(i)
                const vals = Hyprland.workspaces?.values ?? []
                for (let j = 0; j < vals.length; j++) {
                    const id = vals[j].id
                    if (id > 0 && ids.indexOf(id) === -1)
                        ids.push(id)
                }
                ids.sort((a, b) => a - b)
                return ids
            }

            function windowsOf(id) {
                return ServiceWorkspaces.getWorkspace(id)?.toplevels?.values ?? []
            }

            function wsLabel(id) {
                const custom = (SettingsConfig.general.workspaceNames ?? {})[String(id)] ?? ""
                if (custom !== "")
                    return custom
                const given = ServiceWorkspaces.getWorkspace(id)?.name ?? ""
                if (given !== "" && given !== String(id))
                    return given
                return "Workspace " + id
            }

            function setWsLabel(id, name) {
                const names = Object.assign({}, SettingsConfig.general.workspaceNames ?? {})
                if (name === "")
                    delete names[String(id)]
                else
                    names[String(id)] = name
                SettingsConfig.general = Object.assign({}, SettingsConfig.general, { workspaceNames: names })
            }

            function windowMatches(tl) {
                const q = win.search.trim().toLowerCase()
                if (q === "")
                    return true
                return (tl?.title ?? "").toLowerCase().indexOf(q) !== -1 || (tl?.wayland?.appId ?? "").toLowerCase().indexOf(q) !== -1
            }

            function wsMatches(id) {
                const q = win.search.trim().toLowerCase()
                if (q === "")
                    return true
                if (String(id).indexOf(q) !== -1 || win.wsLabel(id).toLowerCase().indexOf(q) !== -1)
                    return true
                const list = win.windowsOf(id)
                for (let i = 0; i < list.length; i++) {
                    if (win.windowMatches(list[i]))
                        return true
                }
                return false
            }

            readonly property var visibleWsIds: win.wsIds.filter(id => win.wsMatches(id))

            function screenRectFor(id) {
                const name = ServiceWorkspaces.getWorkspace(id)?.monitor?.name ?? ""
                const s = Quickshell.screens.find(sc => sc.name === name) ?? win.screen ?? Quickshell.screens[0]
                if (!s)
                    return Qt.rect(0, 0, 1920, 1080)
                return Qt.rect(s.x, s.y, s.width, s.height)
            }

            readonly property real aspect: Math.max(1, win.screen?.width ?? 1920) / Math.max(1, win.screen?.height ?? 1080)

            readonly property var strip: {
                const n = Math.max(1, win.wsIds.length)
                const gap = 18 * win.u
                const avail = win.sw - 128 * win.u
                const tw = Math.min(248 * win.u, (avail - (n - 1) * gap) / n)
                const th = tw / win.aspect
                const total = n * tw + (n - 1) * gap
                return { tw: tw, th: th, gap: gap, x0: (win.sw - total) / 2, y: 112 * win.u }
            }
            readonly property real stripBottom: win.strip.y + win.strip.th + 40 * win.u
            readonly property rect spreadArea: {
                const top = win.stripBottom + 28 * win.u
                return Qt.rect(72 * win.u, top, win.sw - 144 * win.u, Math.max(100, win.sh - 84 * win.u - top))
            }

            function thumbRect(i) {
                const s = win.strip
                return Qt.rect(s.x0 + i * (s.tw + s.gap), s.y, s.tw, s.th)
            }

            function realRectOf(id, g) {
                if (!g || !g.size || !g.at)
                    return Qt.rect(win.sw / 2, win.sh / 2, 0, 0)
                const sr = win.screenRectFor(id)
                const kx = win.sw / Math.max(1, sr.width)
                const ky = win.sh / Math.max(1, sr.height)
                return Qt.rect((g.at[0] - sr.x) * kx, (g.at[1] - sr.y) * ky, g.size[0] * kx, g.size[1] * ky)
            }

            function miniRectOf(id, g) {
                const tr = win.thumbRect(Math.max(0, win.wsIds.indexOf(id)))
                if (!g || !g.size || !g.at)
                    return Qt.rect(tr.x + tr.width / 2, tr.y + tr.height / 2, 0, 0)
                const sr = win.screenRectFor(id)
                const k = Math.min(tr.width / Math.max(1, sr.width), tr.height / Math.max(1, sr.height))
                const ox = tr.x + (tr.width - sr.width * k) / 2
                const oy = tr.y + (tr.height - sr.height * k) / 2
                return Qt.rect(ox + (g.at[0] - sr.x) * k, oy + (g.at[1] - sr.y) * k, g.size[0] * k, g.size[1] * k)
            }

            function spreadLayout(list) {
                const area = win.spreadArea
                const items = []
                for (let i = 0; i < list.length; i++) {
                    const g = list[i]?.lastIpcObject
                    if (!g || !g.size || !g.at || g.size[0] <= 0 || g.size[1] <= 0)
                        continue
                    items.push({ key: String(list[i].address), cx: g.at[0] + g.size[0] / 2, cy: g.at[1] + g.size[1] / 2, w: g.size[0], h: g.size[1] })
                }
                const out = {}
                const n = items.length
                if (n === 0)
                    return out
                const gx = 36 * win.u
                const gy = 20 * win.u
                const lab = 46 * win.u
                items.sort((a, b) => a.cy - b.cy || a.cx - b.cx)
                let best = null
                for (let r = 1; r <= n; r++) {
                    const per = Math.ceil(n / r)
                    const rows = []
                    for (let i = 0; i < n; i += per)
                        rows.push(items.slice(i, i + per).sort((a, b) => a.cx - b.cx))
                    let s = 1
                    let sumH = 0
                    for (const row of rows) {
                        let wsum = 0
                        let hmax = 0
                        for (const it of row) {
                            wsum += it.w
                            hmax = Math.max(hmax, it.h)
                        }
                        s = Math.min(s, (area.width - (row.length - 1) * gx) / wsum)
                        sumH += hmax
                    }
                    s = Math.min(s, (area.height - (rows.length - 1) * gy - rows.length * lab) / sumH)
                    if (!best || s > best.s + 0.0001)
                        best = { s: s, rows: rows }
                }
                const s = Math.max(0.05, best.s)
                const heights = best.rows.map(row => {
                    let h = 0
                    for (const it of row)
                        h = Math.max(h, it.h * s)
                    return h
                })
                let total = (best.rows.length - 1) * gy + best.rows.length * lab
                for (const h of heights)
                    total += h
                let y = area.y + (area.height - total) / 2
                best.rows.forEach((row, ri) => {
                    let rw = (row.length - 1) * gx
                    for (const it of row)
                        rw += it.w * s
                    let x = area.x + (area.width - rw) / 2
                    for (const it of row) {
                        out[it.key] = Qt.rect(x, y + (heights[ri] - it.h * s) / 2, it.w * s, it.h * s)
                        x += it.w * s + gx
                    }
                    y += heights[ri] + lab + gy
                })
                return out
            }

            property int flewWsId: -1
            property bool hideFlyTiles: false
            readonly property bool genieFly: Features.genie && ((SettingsConfig.general ?? {}).genieOverview ?? false)

            function layerFor(id) {
                const i = win.wsIds.indexOf(id)
                return i >= 0 ? layers.itemAt(i) : null
            }

            function flyItems(id) {
                const l = win.layerFor(id)
                return l ? l.flyRects(win.screen?.x ?? 0, win.screen?.y ?? 0) : []
            }

            function activeReady() {
                const l = win.layerFor(win.activeWsId)
                return !l || l.allReady()
            }

            function flyIn() {
                if (!win.shown || win.closing || !win.genieFly)
                    return
                const items = win.flyItems(win.activeWsId)
                if (items.length === 0) {
                    win.hideFlyTiles = false
                    return
                }
                win.flewWsId = win.activeWsId
                ServiceGenie.flyTo(items)
                flyTilesTimer.interval = Math.max(60, ServiceGenie.flyMs + ServiceGenie.flyStagger * (items.length - 1) - 30)
                flyTilesTimer.restart()
            }

            Timer { id: flyInTimer; interval: 40; onTriggered: win.flyIn() }
            Timer { id: flyTilesTimer; onTriggered: win.hideFlyTiles = false }
            Timer {
                id: settleTimer
                interval: 90
                onTriggered: ServiceWorkspaces.refreshToplevels()
            }
            Timer {
                id: confirmTimer
                interval: 3000
                onTriggered: win.confirmClose = false
            }

            function begin() {
                goAnim.stop()
                genieOut.stop()
                settleGate.stop()
                openAnim.stop()
                win.snapTiles = true
                win.enter = 0
                win.leave = 0
                win.fade = 0
                win.goId = -1
                win.closing = false
                win.activeWsId = Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
                win.selectedWsId = win.activeWsId
                win.pickIndex = -1
                win.moveMode = false
                win.confirmClose = false
                win.renamingId = -1
                searchField.text = ""
                win.search = ""
                win.flewWsId = -1
                win.hideFlyTiles = win.genieFly
                win.spreadOn = win.genieFly
                Hyprland.refreshWorkspaces()
                Hyprland.refreshToplevels()
                for (let i = 0; i < thumbs.count; i++) {
                    const s = thumbs.itemAt(i)?.screen
                    if (s)
                        s.refresh()
                }
                if (!win.shown)
                    win.grabBar()
                if (win.barPending) {
                    revealGate.waited = 0
                    revealGate.restart()
                } else {
                    win.reveal()
                }
            }

            function reveal() {
                revealGate.stop()
                if (!win.shouldOpen)
                    return
                win.shown = true
                win.snapTiles = false
                if (win.genieFly) {
                    openAnim.restart()
                    flyInTimer.restart()
                } else {
                    settleGate.waited = 0
                    settleGate.restart()
                }
                searchField.forceActiveFocus()
            }

            Timer {
                id: revealGate
                property int waited: 0
                interval: 16
                repeat: true
                onTriggered: {
                    revealGate.waited += revealGate.interval
                    if (!win.barPending || revealGate.waited >= 120)
                        win.reveal()
                }
            }

            Timer {
                id: settleGate
                property int waited: 0
                interval: 16
                repeat: true
                onTriggered: {
                    settleGate.waited += settleGate.interval
                    if (settleGate.waited >= 220 || (settleGate.waited >= 48 && win.activeReady())) {
                        settleGate.stop()
                        win.spreadOn = true
                        openAnim.restart()
                    }
                }
            }

            function goTo(id, toplevel) {
                if (win.closing || !win.shown)
                    return
                settleGate.stop()
                openAnim.stop()
                win.goId = id
                win.selectedWsId = id
                win.spreadOn = true
                win.closing = true
                win.moveMode = false
                win.renamingId = -1
                const addr = String(toplevel?.address ?? "")
                if (addr !== "")
                    Hyprland.dispatch(`hl.dsp.focus({ window = 'address:${addr.startsWith("0x") ? addr : "0x" + addr}' })`)
                else if (id !== win.activeWsId)
                    ServiceWorkspaces.activateWorkspaceId(id)
                if (win.genieFly && win.flewWsId >= 0) {
                    const flew = win.flewWsId
                    win.flewWsId = -1
                    win.hideFlyTiles = true
                    ServiceGenie.flyFrom(win.flyItems(id), id !== flew)
                    genieOut.restart()
                    return
                }
                goAnim.restart()
            }

            function finishClose() {
                win.dropBar()
                win.barPending = false
                if (GlobalStates.overviewOpen)
                    GlobalStates.overviewOpen = false
                win.shown = false
                win.snapTiles = true
                win.spreadOn = false
                win.closing = false
                win.goId = -1
            }

            Component.onCompleted: if (win.shouldOpen) win.begin()

            onShouldOpenChanged: {
                if (win.shouldOpen) {
                    if (!win.shown || win.closing)
                        win.begin()
                } else if (win.shown && !win.closing) {
                    win.goTo(win.activeWsId)
                }
            }

            NumberAnimation {
                id: openAnim
                target: win; property: "enter"; from: 0; to: 1; duration: M3Motion.scaled(640)
            }

            SequentialAnimation {
                id: goAnim
                ParallelAnimation {
                    NumberAnimation {
                        target: win; property: "leave"; to: 1; duration: M3Motion.scaled(220)
                        easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                    }
                    PauseAnimation { duration: M3Motion.scaled(320) }
                }
                NumberAnimation { target: win; property: "fade"; to: 1; duration: M3Motion.scaled(200); easing.type: Easing.OutCubic }
                ScriptAction { script: win.finishClose() }
            }

            SequentialAnimation {
                id: genieOut
                NumberAnimation {
                    target: win; property: "leave"; to: 1; duration: 220
                    easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                }
                ScriptAction { script: win.finishClose() }
            }

            readonly property real chrome: win.out3(win.band(win.enter, 0.2, 0.75)) * (1 - win.leave)

            function stepSelection(dx) {
                const ids = win.wsIds
                const i = Math.max(0, Math.min(ids.length - 1, Math.max(0, ids.indexOf(win.selectedWsId)) + dx))
                win.selectedWsId = ids[i]
                win.confirmClose = false
            }

            function stepWindow(d) {
                const n = win.windowsOf(win.selectedWsId).length
                if (n === 0)
                    return
                win.pickIndex = win.pickIndex < 0 ? (d > 0 ? 0 : n - 1) : (win.pickIndex + d + n) % n
            }

            function moveAllTo(targetId) {
                const source = win.selectedWsId
                win.moveMode = false
                if (targetId === source)
                    return
                const list = win.windowsOf(source).slice()
                for (let i = 0; i < list.length; i++)
                    ServiceWorkspaces.moveWindowToWorkspace(list[i].address, targetId)
                if (list.length > 0 && Hyprland.focusedMonitor?.activeWorkspace?.id !== win.activeWsId)
                    ServiceWorkspaces.activateWorkspaceId(win.activeWsId)
                win.selectedWsId = targetId
                settleTimer.restart()
            }

            function closeAll(id) {
                const list = win.windowsOf(id).slice()
                for (let i = 0; i < list.length; i++)
                    list[i]?.wayland?.close()
                win.confirmClose = false
                settleTimer.restart()
            }

            function newWorkspace() {
                const busy = win.wsIds.filter(id => win.windowsOf(id).length > 0 || id === win.activeWsId)
                let id = 1
                while (busy.indexOf(id) !== -1)
                    id++
                win.goTo(id)
            }

            function startRename() {
                win.moveMode = false
                win.renamingId = win.selectedWsId
            }

            function onThumbClicked(id) {
                if (win.closing)
                    return
                if (win.moveMode)
                    win.moveAllTo(id)
                else if (id === win.selectedWsId)
                    win.goTo(id)
                else
                    win.selectedWsId = id
                win.confirmClose = false
            }

            function onWindowClicked(id, toplevel) {
                if (win.closing)
                    return
                if (win.moveMode)
                    win.moveAllTo(id)
                else
                    win.goTo(id, toplevel)
                win.confirmClose = false
            }

            function wsIdAt(wx, wy) {
                for (let i = 0; i < thumbs.count; i++) {
                    const s = thumbs.itemAt(i)?.screen
                    if (s && wx >= s.x && wx <= s.x + s.width && wy >= s.y && wy <= s.y + s.height + 34 * win.u)
                        return s.wsId
                }
                return -1
            }

            Item {
                id: backdrop
                anchors.fill: parent
                opacity: win.out3(win.band(win.enter, 0, 0.25)) * (1 - win.fade) * (win.genieFly && win.closing ? 1 - win.leave : 1)

                Image {
                    id: backdropImage
                    anchors.fill: parent
                    source: WallpaperTheme.wallpaperScreen
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(960, 540)
                    asynchronous: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 64
                        autoPaddingEnabled: false
                        brightness: -0.45
                        saturation: 0.25
                    }
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    color: Qt.alpha(Colors.surface, 0.36)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (win.moveMode)
                            win.moveMode = false
                        else
                            win.goTo(win.activeWsId)
                    }
                }
            }

            Repeater {
                id: thumbs
                model: win.wsIds

                delegate: Item {
                    id: slot

                    required property int modelData
                    required property int index
                    readonly property alias screen: scr

                    readonly property rect cell: win.thumbRect(slot.index)
                    readonly property bool isSel: win.selectedWsId === slot.modelData
                    readonly property bool isActive: win.activeWsId === slot.modelData
                    readonly property bool isGo: win.goId === slot.modelData
                    readonly property bool dimmed: !win.wsMatches(slot.modelData)
                    property real selAmt: slot.isSel && !win.closing ? 1 : 0
                    Behavior on selAmt { SpatialAnim { speed: "fast" } }

                    readonly property real g: 6 * win.u * slot.selAmt
                    readonly property real lead: 0.06 + 0.03 * slot.index
                    readonly property real appear: win.genieFly ? 1 : win.out3(win.band(win.enter, slot.lead, slot.lead + 0.45))
                    readonly property real lift: (1 - slot.appear) * -36 * win.u - win.leave * 40 * win.u

                    readonly property bool holds: win.spreadOn && (win.closing ? slot.isGo : slot.isSel)
                    property bool returning: false
                    onHoldsChanged: {
                        if (!slot.holds && win.shown && !win.snapTiles) {
                            slot.returning = true
                            returnTimer.restart()
                        } else {
                            slot.returning = false
                            returnTimer.stop()
                        }
                    }
                    Timer { id: returnTimer; interval: 300; onTriggered: slot.returning = false }

                    z: slot.isSel ? 2 : 1

                    OverviewScreen {
                        id: scr

                        wsId: slot.modelData
                        x: slot.cell.x - slot.g
                        y: slot.cell.y - slot.g / win.aspect + slot.lift
                        width: slot.cell.width + 2 * slot.g
                        height: slot.cell.height + 2 * slot.g / win.aspect
                        radius: 14 * win.u
                        opacity: slot.appear * (1 - win.leave) * (slot.dimmed ? 0.35 : 1)

                        screenRect: win.screenRectFor(slot.modelData)
                        barUrl: scr.screenRect.x === (win.screen?.x ?? 0) && scr.screenRect.y === (win.screen?.y ?? 0) ? win.barUrl : ""
                        restWidth: slot.cell.width
                        ui: 1 - win.leave
                        live: false
                        tilesInteractive: false
                        hideTiles: slot.holds || slot.returning
                        selected: slot.isSel && !win.closing
                        dropTarget: ghost.toplevel !== null && ghost.targetWsId === slot.modelData && ghost.sourceWsId !== slot.modelData
                        moveTarget: win.moveMode && !slot.isSel
                        draggingToplevel: ghost.toplevel
                        search: win.search

                        onScreenClicked: win.onThumbClicked(slot.modelData)
                    }

                    MouseArea {
                        x: slot.cell.x
                        y: slot.cell.y + slot.cell.height + 6 * win.u + slot.lift
                        width: slot.cell.width
                        height: 30 * win.u
                        enabled: slot.appear > 0.5 && !win.closing
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.onThumbClicked(slot.modelData)
                        onDoubleClicked: {
                            win.selectedWsId = slot.modelData
                            win.startRename()
                        }
                    }

                    RowLayout {
                        x: slot.cell.x
                        y: slot.cell.y + slot.cell.height + 10 * win.u + slot.lift
                        width: slot.cell.width
                        height: 24 * win.u
                        spacing: 7 * win.u
                        opacity: slot.appear * (1 - win.leave) * (slot.dimmed ? 0.35 : 1)
                        clip: true

                        Rectangle {
                            Layout.preferredWidth: Math.max(24 * win.u, numText.implicitWidth + 12 * win.u)
                            Layout.preferredHeight: 24 * win.u
                            radius: 8 * win.u
                            color: slot.isSel ? Colors.primary : Colors.surfaceContainerHighest
                            Behavior on color { EffectsColorAnim { speed: "fast" } }

                            CustomText {
                                id: numText
                                anchors.centerIn: parent
                                content: slot.modelData
                                size: Math.round(13 * win.u)
                                weight: 700
                                customColor: slot.isSel ? Colors.primaryText : Colors.surfaceText
                            }
                        }

                        CustomText {
                            Layout.fillWidth: true
                            visible: win.renamingId !== slot.modelData
                            content: win.wsLabel(slot.modelData)
                            size: Math.round(14 * win.u)
                            weight: slot.isSel ? 600 : 500
                            elide: Text.ElideRight
                            customColor: slot.isSel ? Colors.surfaceText : Colors.surfaceVariantText
                        }

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24 * win.u
                            visible: win.renamingId === slot.modelData
                            radius: 7 * win.u
                            color: Colors.surfaceContainerHighest
                            border.width: 2
                            border.color: Colors.primary

                            TextInput {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                id: renameField
                                anchors.fill: parent
                                anchors.leftMargin: 8 * win.u
                                anchors.rightMargin: 8 * win.u
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: Math.round(14 * win.u)
                                font.family: SettingsConfig.general.defaultFont ?? "Rubik"
                                font.weight: 600
                                color: Colors.surfaceText
                                selectionColor: Colors.primary
                                selectedTextColor: Colors.primaryText
                                clip: true

                                Connections {
                                    target: win
                                    function onRenamingIdChanged() {
                                        if (win.renamingId === slot.modelData) {
                                            const custom = (SettingsConfig.general.workspaceNames ?? {})[String(slot.modelData)] ?? ""
                                            renameField.text = custom
                                            renameField.forceActiveFocus()
                                            renameField.selectAll()
                                        }
                                    }
                                }

                                Keys.onReturnPressed: {
                                    win.setWsLabel(slot.modelData, renameField.text.trim())
                                    win.renamingId = -1
                                    searchField.forceActiveFocus()
                                }
                                Keys.onEnterPressed: {
                                    win.setWsLabel(slot.modelData, renameField.text.trim())
                                    win.renamingId = -1
                                    searchField.forceActiveFocus()
                                }
                                Keys.onEscapePressed: {
                                    win.renamingId = -1
                                    searchField.forceActiveFocus()
                                }

                                CustomText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: renameField.text === ""
                                    content: "Workspace " + slot.modelData
                                    size: Math.round(13 * win.u)
                                    customColor: Colors.outline
                                }
                            }
                        }

                        Rectangle {
                            visible: slot.isActive && win.renamingId !== slot.modelData
                            Layout.preferredWidth: 8 * win.u
                            Layout.preferredHeight: 8 * win.u
                            radius: height / 2
                            color: Colors.tertiary
                        }
                    }
                }
            }

            Item {
                id: emptyState

                readonly property bool isEmpty: win.windowsOf(win.selectedWsId).length === 0
                property real amount: emptyState.isEmpty && win.spreadOn && !win.closing ? 1 : 0
                Behavior on amount { EffectsAnim {} }

                x: win.spreadArea.x
                y: win.spreadArea.y
                width: win.spreadArea.width
                height: win.spreadArea.height
                opacity: emptyState.amount * win.chrome
                visible: opacity > 0.01

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 14 * win.u

                    MaterialIconSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        content: "desktop_windows"
                        iconSize: Math.round(64 * win.u)
                        customColor: Colors.primary
                    }

                    CustomText {
                        Layout.alignment: Qt.AlignHCenter
                        content: win.wsLabel(win.selectedWsId) + " is empty"
                        size: Math.round(28 * win.u)
                        weight: 600
                    }

                    CustomText {
                        Layout.alignment: Qt.AlignHCenter
                        content: "Press Enter to go there, or drag a window onto it in the strip"
                        size: Math.round(17 * win.u)
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            Repeater {
                id: layers
                model: win.wsIds

                delegate: Item {
                    id: wsLayer

                    required property int modelData
                    required property int index

                    readonly property var slots: win.spreadLayout(win.windowsOf(wsLayer.modelData))

                    function flyRects(dx, dy) {
                        const out = []
                        for (let i = 0; i < tiles.count; i++) {
                            const t = tiles.itemAt(i)
                            if (!t || !t.placed || !t.modelData?.address)
                                continue
                            out.push({ address: t.modelData.address, rect: [Math.round(dx + t.x), Math.round(dy + t.y), Math.round(t.width), Math.round(t.height)] })
                        }
                        return out
                    }

                    function allReady() {
                        for (let i = 0; i < tiles.count; i++) {
                            const t = tiles.itemAt(i)
                            if (t && t.placed && !t.ready)
                                return false
                        }
                        return true
                    }

                    anchors.fill: parent
                    z: win.selectedWsId === wsLayer.modelData ? 6 : 5

                    Repeater {
                        id: tiles
                        model: ServiceWorkspaces.getWorkspace(wsLayer.modelData)?.toplevels ?? null

                        delegate: OverviewSpreadTile {
                            id: tile

                            mode: !win.spreadOn ? (wsLayer.modelData === win.activeWsId ? "real" : "mini")
                                : win.closing ? (wsLayer.modelData === win.goId ? "real" : "mini")
                                : (wsLayer.modelData === win.selectedWsId ? "spread" : "mini")
                            realRect: win.realRectOf(wsLayer.modelData, tile.geo)
                            miniRect: win.miniRectOf(wsLayer.modelData, tile.geo)
                            spreadRect: wsLayer.slots[String(tile.modelData?.address ?? "")] ?? tile.miniRect
                            u: win.u
                            snap: win.snapTiles
                            holdUntilReady: !win.spreadOn
                            hidden: (wsLayer.modelData === win.activeWsId && win.hideFlyTiles) || (wsLayer.modelData === win.goId && win.genieFly && win.closing)
                            dimmed: !win.windowMatches(tile.modelData)
                            picked: wsLayer.modelData === win.selectedWsId && tile.index === win.pickIndex && !win.closing
                            dragging: ghost.toplevel === tile.modelData
                            interactive: win.spreadOn && !win.closing && wsLayer.modelData === win.selectedWsId
                            liveAllowed: win.shown

                            onActivated: win.onWindowClicked(wsLayer.modelData, tile.modelData)
                            onDragStarted: (wx, wy) => ghost.begin(tile.modelData, wx, wy)
                            onDragMoved: (wx, wy) => ghost.moveTo(wx, wy)
                            onDragEnded: ghost.finish()
                        }
                    }
                }
            }

            Item {
                id: topBar
                x: 64 * win.u
                y: 28 * win.u + (1 - win.out3(win.band(win.enter, 0.2, 0.75))) * -28 * win.u
                width: win.sw - 128 * win.u
                height: 60 * win.u
                opacity: win.chrome
                visible: opacity > 0.01
                z: 4

                MouseArea {
                    anchors.fill: parent
                }

                RowLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 18 * win.u

                    MaterialIconSymbol {
                        content: "space_dashboard"
                        iconSize: Math.round(30 * win.u)
                        fill: 1
                        customColor: Colors.primary
                    }

                    CustomText {
                        content: "Workspaces"
                        size: Math.round(24 * win.u)
                        weight: 600
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.preferredWidth: 320 * win.u
                        Layout.preferredHeight: 46 * win.u
                        radius: height / 2
                        color: Qt.alpha(Colors.surfaceContainerHighest, 0.85)
                        border.width: searchField.text !== "" ? 2 : 0
                        border.color: Colors.primary

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16 * win.u
                            anchors.rightMargin: 16 * win.u
                            spacing: 10 * win.u

                            MaterialIconSymbol {
                                content: "search"
                                iconSize: Math.round(20 * win.u)
                                customColor: Colors.primary
                            }

                            TextInput {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                id: searchField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: Math.round(16 * win.u)
                                font.family: SettingsConfig.general.defaultFont ?? "Rubik"
                                color: Colors.surfaceText
                                selectionColor: Colors.primary
                                selectedTextColor: Colors.primaryText
                                clip: true
                                focus: true

                                onTextChanged: {
                                    win.search = searchField.text
                                    const ids = win.visibleWsIds
                                    if (ids.length > 0 && ids.indexOf(win.selectedWsId) === -1)
                                        win.selectedWsId = ids[0]
                                }

                                Keys.onPressed: event => {
                                    const k = event.key
                                    if (k === Qt.Key_Left) win.stepSelection(-1)
                                    else if (k === Qt.Key_Right) win.stepSelection(1)
                                    else if (k === Qt.Key_Tab || k === Qt.Key_Down) win.stepWindow(1)
                                    else if (k === Qt.Key_Backtab || k === Qt.Key_Up) win.stepWindow(-1)
                                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                        if (win.moveMode) win.moveAllTo(win.selectedWsId)
                                        else if (win.pickIndex >= 0) win.goTo(win.selectedWsId, win.windowsOf(win.selectedWsId)[win.pickIndex])
                                        else win.goTo(win.selectedWsId)
                                    } else if (k === Qt.Key_F2) win.startRename()
                                    else if (k === Qt.Key_Escape) {
                                        if (win.moveMode) win.moveMode = false
                                        else if (win.confirmClose) win.confirmClose = false
                                        else if (win.pickIndex >= 0) win.pickIndex = -1
                                        else if (searchField.text !== "") searchField.text = ""
                                        else win.goTo(win.activeWsId)
                                    } else return
                                    event.accepted = true
                                }

                                CustomText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    content: "Search windows"
                                    size: Math.round(16 * win.u)
                                    customColor: Colors.outline
                                    visible: searchField.text === ""
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12 * win.u
                    visible: !win.moveMode

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.preferredWidth: Math.max(38 * win.u, selNum.implicitWidth + 16 * win.u)
                        Layout.preferredHeight: 38 * win.u
                        radius: 12 * win.u
                        color: Colors.primaryContainer

                        CustomText {
                            id: selNum
                            anchors.centerIn: parent
                            content: win.selectedWsId
                            size: Math.round(20 * win.u)
                            weight: 700
                            customColor: Colors.primaryContainerText
                        }
                    }

                    CustomText {
                        content: win.wsLabel(win.selectedWsId)
                        size: Math.round(22 * win.u)
                        weight: 600
                    }

                    CustomText {
                        readonly property int n: win.windowsOf(win.selectedWsId).length
                        content: n === 0 ? "empty" : n + (n === 1 ? " window" : " windows")
                        size: Math.round(18 * win.u)
                        customColor: Colors.surfaceVariantText
                    }
                }

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    visible: win.moveMode
                    content: "Pick where to move " + win.windowsOf(win.selectedWsId).length + " windows"
                    size: Math.round(20 * win.u)
                    weight: 600
                    customColor: Colors.tertiary
                }

                RowLayout {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10 * win.u

                    TopButton {
                        u: win.u
                        visible: !win.moveMode
                        icon: "edit"
                        label: "Rename"
                        onClicked: win.startRename()
                    }
                    TopButton {
                        u: win.u
                        icon: win.moveMode ? "close" : "move_group"
                        label: win.moveMode ? "Cancel move" : "Move all to…"
                        enabledState: win.moveMode || win.windowsOf(win.selectedWsId).length > 0
                        onClicked: win.moveMode = !win.moveMode
                    }
                    TopButton {
                        u: win.u
                        visible: !win.moveMode
                        icon: win.confirmClose ? "warning" : "delete_sweep"
                        label: win.confirmClose ? "Close " + win.windowsOf(win.selectedWsId).length + "?" : "Close all"
                        danger: true
                        enabledState: win.windowsOf(win.selectedWsId).length > 0
                        onClicked: {
                            if (win.confirmClose) {
                                win.closeAll(win.selectedWsId)
                            } else {
                                win.confirmClose = true
                                confirmTimer.restart()
                            }
                        }
                    }
                    TopButton {
                        u: win.u
                        visible: !win.moveMode
                        icon: "add"
                        label: "New"
                        onClicked: win.newWorkspace()
                    }
                    TopButton {
                        u: win.u
                        icon: "close"
                        round: true
                        onClicked: win.goTo(win.activeWsId)
                    }
                    TopButton {
                        u: win.u
                        visible: !win.moveMode
                        icon: "arrow_forward"
                        label: "Go"
                        filled: true
                        onClicked: {
                            if (win.pickIndex >= 0)
                                win.goTo(win.selectedWsId, win.windowsOf(win.selectedWsId)[win.pickIndex])
                            else
                                win.goTo(win.selectedWsId)
                        }
                    }
                }
            }

            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.sh - 50 * win.u
                spacing: 24 * win.u
                opacity: win.chrome * 0.9
                z: 4

                Repeater {
                    model: [
                        { keys: "← →", text: "workspace" },
                        { keys: "Tab", text: "window" },
                        { keys: "Enter", text: "go" },
                        { keys: "Esc", text: "back" },
                        { keys: "F2", text: "rename" },
                        { keys: "", text: "middle-click closes a window, drag one onto a workspace to move it" }
                    ]

                    delegate: RowLayout {
                        required property var modelData
                        spacing: 8 * win.u

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            visible: modelData.keys !== ""
                            Layout.preferredWidth: keyText.implicitWidth + 16 * win.u
                            Layout.preferredHeight: 24 * win.u
                            radius: 7 * win.u
                            color: Colors.surfaceContainerHighest

                            CustomText {
                                id: keyText
                                anchors.centerIn: parent
                                content: modelData.keys
                                size: Math.round(13 * win.u)
                                weight: 600
                            }
                        }

                        CustomText {
                            content: modelData.text
                            size: Math.round(15 * win.u)
                            customColor: Colors.surfaceVariantText
                        }
                    }
                }
            }

            Item {
                id: ghost

                property var toplevel: null
                property int targetWsId: -1

                readonly property string appId: ServiceApps.toplevelAppId(ghost.toplevel?.wayland)
                readonly property string title: ghost.toplevel?.title ?? ""
                readonly property int sourceWsId: ghost.toplevel?.workspace?.id ?? -1

                width: Math.min(260 * win.u, ghostRow.implicitWidth + 28 * win.u)
                height: 40 * win.u
                z: 1000
                visible: ghost.toplevel !== null

                function begin(tl, wx, wy) {
                    ghost.toplevel = tl
                    ghost.moveTo(wx, wy)
                }

                function moveTo(wx, wy) {
                    ghost.x = wx - ghost.width / 2
                    ghost.y = wy - ghost.height / 2
                    ghost.targetWsId = win.wsIdAt(wx, wy)
                }

                function finish() {
                    const tl = ghost.toplevel
                    const target = ghost.targetWsId
                    const source = ghost.sourceWsId
                    ghost.toplevel = null
                    ghost.targetWsId = -1
                    if (!tl || target < 1 || target === source)
                        return
                    ServiceWorkspaces.moveWindowToWorkspace(tl.address, target)
                    settleTimer.restart()
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    radius: height / 2
                    color: Colors.primaryContainer

                    RowLayout {
                        id: ghostRow
                        anchors.fill: parent
                        anchors.leftMargin: 14 * win.u
                        anchors.rightMargin: 14 * win.u
                        spacing: 8 * win.u

                        Image {
                            Layout.preferredWidth: 20 * win.u
                            Layout.preferredHeight: 20 * win.u
                            source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(ghost.appId)?.icon, "image-missing")
                            sourceSize: Qt.size(24, 24)
                            fillMode: Image.PreserveAspectFit
                        }

                        CustomText {
                            Layout.fillWidth: true
                            content: ghost.title !== "" ? ghost.title : ghost.appId
                            size: Math.round(13 * win.u)
                            weight: 600
                            elide: Text.ElideRight
                            customColor: Colors.primaryContainerText
                        }
                    }
                }
            }
        }
    }

    component TopButton: Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: tb

        property real u: 1
        property string icon: ""
        property string label: ""
        property bool filled: false
        property bool danger: false
        property bool round: false
        property bool enabledState: true
        signal clicked()

        implicitHeight: 48 * tb.u
        implicitWidth: tb.round ? tb.implicitHeight : tbRow.implicitWidth + 40 * tb.u
        radius: tbArea.containsMouse && tb.enabledState ? 15 * tb.u : height / 2
        opacity: tb.enabledState ? 1 : 0.4
        color: tb.filled ? Colors.primary : Qt.alpha(Colors.surfaceContainerHighest, tbArea.containsMouse ? 1 : 0.85)
        Behavior on radius { SpatialAnim { speed: "fast" } }

        readonly property color tint: tb.filled ? Colors.primaryText : tb.danger ? Colors.error : Colors.surfaceText

        RowLayout {
            id: tbRow
            anchors.centerIn: parent
            spacing: 8 * tb.u

            MaterialIconSymbol {
                content: tb.icon
                iconSize: Math.round(22 * tb.u)
                customColor: tb.tint
            }

            CustomText {
                visible: tb.label !== ""
                content: tb.label
                size: Math.round(17 * tb.u)
                weight: 600
                customColor: tb.tint
            }
        }

        MouseArea {
            id: tbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: tb.enabledState
            cursorShape: Qt.PointingHandCursor
            onClicked: tb.clicked()
        }
    }
}
