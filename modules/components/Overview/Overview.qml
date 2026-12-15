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
            WlrLayershell.keyboardFocus: win.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            screen: {
                const name = Hyprland.focusedMonitor?.name ?? ""
                return Quickshell.screens.find(s => s.name === name) ?? null
            }

            readonly property var glideCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
            readonly property real sw: win.screen ? win.screen.width : win.width
            readonly property real sh: win.screen ? win.screen.height : win.height
            readonly property real u: Math.min(win.sw / 1920, win.sh / 1080)
            readonly property int slotCount: 10

            property int activeWsId: 1
            property int selectedWsId: 1
            property int goId: -1
            property bool closing: false
            property string search: ""
            property bool moveMode: false
            property bool confirmClose: false
            property int renamingId: -1

            property real enter: 0
            property real settle: 0
            property real grow: 0
            property real away: 0
            property real leave: 0
            property real fade: 0
            property var barShot: null
            property bool barPending: false
            readonly property url barUrl: win.barShot ? win.barShot.url : ""

            function grabBar() {
                win.barShot = null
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

            readonly property var decel: [0.05, 0.7, 0.1, 1.0, 1, 1]
            readonly property var accel: [0.3, 0.0, 0.8, 0.15, 1, 1]
            readonly property var standard: [0.2, 0.0, 0.0, 1.0, 1, 1]

            function band(t, a, b) {
                return Math.max(0, Math.min(1, (t - a) / (b - a)))
            }
            function out3(t) {
                return 1 - Math.pow(1 - t, 3)
            }
            function lerp(a, b, t) {
                return a + (b - a) * t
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

            function wsMatches(id) {
                const q = win.search.trim().toLowerCase()
                if (q === "")
                    return true
                if (String(id).indexOf(q) !== -1 || win.wsLabel(id).toLowerCase().indexOf(q) !== -1)
                    return true
                const list = win.windowsOf(id)
                for (let i = 0; i < list.length; i++) {
                    if ((list[i]?.title ?? "").toLowerCase().indexOf(q) !== -1 || (list[i]?.wayland?.appId ?? "").toLowerCase().indexOf(q) !== -1)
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
            readonly property real areaTop: 116 * win.u
            readonly property real areaBottom: win.sh - 76 * win.u
            readonly property real labelH: 44 * win.u
            readonly property var grid: {
                const n = Math.max(1, win.wsIds.length)
                const W = win.sw - 240 * win.u
                const H = win.areaBottom - win.areaTop
                const gx = 40 * win.u
                const gy = 22 * win.u
                let best = { cols: 1, rows: n, cw: 0 }
                for (let c = 1; c <= n; c++) {
                    const r = Math.ceil(n / c)
                    const cw = Math.min((W - (c - 1) * gx) / c, ((H - (r - 1) * gy) / r - win.labelH) * win.aspect, 720 * win.u)
                    if (cw > best.cw + 0.5)
                        best = { cols: c, rows: r, cw: cw }
                }
                return { cols: best.cols, rows: best.rows, cw: best.cw, ch: best.cw / win.aspect, gx: gx, gy: gy }
            }

            function cellRect(i) {
                const g = win.grid
                const r = Math.floor(i / g.cols)
                const c = i % g.cols
                const inRow = Math.min(g.cols, win.wsIds.length - r * g.cols)
                const rowW = inRow * g.cw + (inRow - 1) * g.gx
                const totalH = g.rows * (g.ch + win.labelH) + (g.rows - 1) * g.gy
                return Qt.rect((win.sw - rowW) / 2 + c * (g.cw + g.gx),
                               win.areaTop + (win.areaBottom - win.areaTop - totalH) / 2 + r * (g.ch + win.labelH + g.gy),
                               g.cw, g.ch)
            }

            function gridDistance(a, b) {
                const ia = win.wsIds.indexOf(a)
                const ib = win.wsIds.indexOf(b)
                if (ia < 0 || ib < 0)
                    return 0
                const c = win.grid.cols
                return Math.hypot((ia % c) - (ib % c), Math.floor(ia / c) - Math.floor(ib / c))
            }

            property int flewWsId: -1
            property bool hideFlyTiles: false
            readonly property bool genieFly: Features.genie && ((SettingsConfig.general ?? {}).genieOverview ?? false)

            function screenItem(id) {
                const i = win.wsIds.indexOf(id)
                const d = i >= 0 ? wall.itemAt(i) : null
                return d ? d.screen : null
            }

            function flyItems(id) {
                const s = win.screenItem(id)
                return s ? s.flyRects(win.screen?.x ?? 0, win.screen?.y ?? 0) : []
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
                settleAnim.stop()
                win.settle = win.genieFly ? 1 : 0
                win.grow = 0
                win.away = 0
                win.leave = 0
                win.fade = 0
                win.enter = 0
                win.closing = false
                win.goId = -1
                win.activeWsId = Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
                win.selectedWsId = win.activeWsId
                win.moveMode = false
                win.confirmClose = false
                win.renamingId = -1
                searchField.text = ""
                win.search = ""
                win.flewWsId = -1
                win.hideFlyTiles = win.genieFly
                Hyprland.refreshWorkspaces()
                Hyprland.refreshToplevels()
                for (let i = 0; i < wall.count; i++) {
                    const s = wall.itemAt(i)?.screen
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
                openAnim.restart()
                if (!win.genieFly) {
                    settleGate.waited = 0
                    settleGate.restart()
                }
                if (win.genieFly)
                    flyInTimer.restart()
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

            function goTo(id, toplevel) {
                if (win.closing || !win.shown)
                    return
                win.closing = true
                win.goId = id
                win.selectedWsId = id
                win.moveMode = false
                win.renamingId = -1
                openAnim.stop()
                settleGate.stop()
                settleAnim.stop()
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
                win.barShot = null
                win.barPending = false
                if (GlobalStates.overviewOpen)
                    GlobalStates.overviewOpen = false
                win.shown = false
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
                target: win; property: "enter"; from: 0; to: 1; duration: 1000
            }

            NumberAnimation {
                id: settleAnim
                target: win; property: "settle"; to: 1; duration: 600
                easing.type: Easing.BezierSpline; easing.bezierCurve: win.glideCurve
            }

            Timer {
                id: settleGate
                property int waited: 0
                interval: 16
                repeat: true
                onTriggered: {
                    settleGate.waited += settleGate.interval
                    const s = win.screenItem(win.activeWsId)
                    if (settleGate.waited >= 220 || (settleGate.waited >= 80 && (!s || s.captured) && !win.barPending)) {
                        settleGate.stop()
                        settleAnim.restart()
                    }
                }
            }

            SequentialAnimation {
                id: goAnim
                ParallelAnimation {
                    NumberAnimation {
                        target: win; property: "away"; to: 1; duration: 280
                        easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                    }
                    NumberAnimation {
                        target: win; property: "leave"; to: 1; duration: 220
                        easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 60 }
                        NumberAnimation {
                            target: win; property: "grow"; to: 1; duration: 600
                            easing.type: Easing.BezierSpline; easing.bezierCurve: win.glideCurve
                        }
                    }
                }
                NumberAnimation { target: win; property: "fade"; to: 1; duration: 160; easing.type: Easing.OutCubic }
                ScriptAction { script: win.finishClose() }
            }

            SequentialAnimation {
                id: genieOut
                ParallelAnimation {
                    NumberAnimation {
                        target: win; property: "away"; to: 1; duration: 220
                        easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                    }
                    NumberAnimation {
                        target: win; property: "leave"; to: 1; duration: 220
                        easing.type: Easing.BezierSpline; easing.bezierCurve: win.accel
                    }
                }
                ScriptAction { script: win.finishClose() }
            }

            readonly property real chrome: win.out3(win.band(win.enter, 0.42, 0.82)) * (1 - win.leave)

            function stepSelection(dx, dy) {
                const ids = win.wsIds
                let i = Math.max(0, ids.indexOf(win.selectedWsId))
                const c = win.grid.cols
                if (dx !== 0)
                    i = Math.max(0, Math.min(ids.length - 1, i + dx))
                if (dy !== 0) {
                    const j = i + dy * c
                    if (j >= 0 && j < ids.length)
                        i = j
                }
                win.selectedWsId = ids[i]
                win.confirmClose = false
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

            function onScreenClicked(id) {
                if (win.closing)
                    return
                if (win.moveMode)
                    win.moveAllTo(id)
                else
                    win.goTo(id)
                win.confirmClose = false
            }

            function onLabelClicked(id) {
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
                for (let i = 0; i < wall.count; i++) {
                    const s = wall.itemAt(i)?.screen
                    if (s && wx >= s.x && wx <= s.x + s.width && wy >= s.y && wy <= s.y + s.height)
                        return s.wsId
                }
                return -1
            }

            Item {
                id: backdrop
                anchors.fill: parent
                opacity: win.out3(win.band(win.enter, 0, 0.2)) * (1 - win.fade) * (win.genieFly && win.closing ? 1 - win.leave : 1)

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
                id: wall
                model: win.wsIds

                delegate: Item {
                    id: slot

                    required property int modelData
                    required property int index
                    readonly property alias screen: scr

                    readonly property rect cell: win.cellRect(slot.index)
                    readonly property bool isSel: win.selectedWsId === slot.modelData
                    readonly property bool isActive: win.activeWsId === slot.modelData
                    readonly property bool isGo: win.goId === slot.modelData
                    property real selAmt: slot.isSel && !win.closing ? 1 : 0
                    Behavior on selAmt { SpatialAnim { speed: "fast" } }

                    readonly property real g: 10 * win.u * slot.selAmt
                    readonly property real restX: slot.cell.x - slot.g
                    readonly property real restY: slot.cell.y - slot.g / win.aspect
                    readonly property real restW: slot.cell.width + 2 * slot.g
                    readonly property real restH: slot.cell.height + 2 * slot.g / win.aspect

                    readonly property real full: Math.max(slot.isActive ? 1 - win.settle : 0, slot.isGo ? win.grow : 0)
                    readonly property real delay: 0.26 + 0.07 * win.gridDistance(slot.modelData, win.activeWsId)
                    readonly property real appear: slot.isActive ? 1 : win.out3(win.band(win.enter, slot.delay, slot.delay + 0.56))
                    readonly property rect goCell: win.goId >= 0 ? win.cellRect(Math.max(0, win.wsIds.indexOf(win.goId))) : Qt.rect(0, 0, 0, 0)
                    readonly property real pushX: {
                        const dx = (slot.cell.x + slot.cell.width / 2) - (slot.goCell.x + slot.goCell.width / 2)
                        const dy = (slot.cell.y + slot.cell.height / 2) - (slot.goCell.y + slot.goCell.height / 2)
                        return dx / Math.max(1, Math.hypot(dx, dy))
                    }
                    readonly property real pushY: {
                        const dx = (slot.cell.x + slot.cell.width / 2) - (slot.goCell.x + slot.goCell.width / 2)
                        const dy = (slot.cell.y + slot.cell.height / 2) - (slot.goCell.y + slot.goCell.height / 2)
                        return dy / Math.max(1, Math.hypot(dx, dy))
                    }
                    readonly property real push: slot.isGo ? 0 : 90 * win.u * win.away
                    readonly property bool dimmed: !win.wsMatches(slot.modelData)
                    readonly property real labelIn: slot.isActive ? win.out3(win.band(win.settle, 0.6, 1)) : slot.appear

                    z: slot.full > 0 ? 10 : slot.isSel ? 2 : 1

                    OverviewScreen {
                        id: scr

                        wsId: slot.modelData
                        x: win.lerp(slot.restX, 0, slot.full) + slot.pushX * slot.push
                        y: win.lerp(slot.restY + (1 - slot.appear) * 50 * win.u, 0, slot.full) + slot.pushY * slot.push
                        width: win.lerp(slot.restW, win.sw, slot.full)
                        height: win.lerp(slot.restH, win.sh, slot.full)
                        radius: 22 * win.u * (1 - slot.full)
                        opacity: slot.isGo ? 1 : slot.appear * (1 - win.away) * (slot.dimmed ? 0.35 : 1)
                        Behavior on opacity { enabled: !win.closing && win.settle >= 1; EffectsAnim { speed: "fast" } }

                        screenRect: win.screenRectFor(slot.modelData)
                        barUrl: scr.screenRect.x === (win.screen?.x ?? 0) && scr.screenRect.y === (win.screen?.y ?? 0) ? win.barUrl : ""
                        restWidth: slot.cell.width
                        ui: (1 - slot.full) * (win.closing ? 1 - win.leave : 1)
                        wallOpacity: slot.isActive && !win.closing ? win.out3(win.band(win.enter, 0, 0.15)) : slot.isGo ? 1 - win.fade : 1
                        live: win.shown && slot.isSel
                        hideTiles: (slot.isActive && win.hideFlyTiles) || (slot.isGo && win.genieFly && win.closing)
                        selected: slot.isSel && !win.closing
                        dropTarget: ghost.toplevel !== null && ghost.targetWsId === slot.modelData && ghost.sourceWsId !== slot.modelData
                        moveTarget: win.moveMode && !slot.isSel
                        draggingToplevel: ghost.toplevel
                        search: win.search

                        onScreenClicked: win.onScreenClicked(slot.modelData)
                        onWindowClicked: tl => win.onWindowClicked(slot.modelData, tl)
                        onWindowDragStarted: (tl, wx, wy) => ghost.begin(tl, wx, wy)
                        onWindowDragMoved: (wx, wy) => ghost.moveTo(wx, wy)
                        onWindowDragEnded: ghost.finish()
                    }

                    MouseArea {
                        x: slot.restX
                        y: slot.restY + slot.restH + 6 * win.u
                        width: slot.restW
                        height: 40 * win.u
                        enabled: slot.labelIn > 0.5 && !win.closing
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.onLabelClicked(slot.modelData)
                        onDoubleClicked: {
                            win.selectedWsId = slot.modelData
                            win.startRename()
                        }
                    }

                    RowLayout {
                        x: slot.restX + 2 * win.u
                        y: slot.restY + slot.restH + 12 * win.u + (1 - slot.labelIn) * (slot.isActive ? 16 : 50) * win.u
                        width: slot.restW - 4 * win.u
                        height: 30 * win.u
                        spacing: 9 * win.u
                        opacity: slot.labelIn * (1 - win.away) * (1 - win.leave) * (slot.dimmed ? 0.35 : 1)
                        clip: true

                        Rectangle {
                            Layout.preferredWidth: Math.max(28 * win.u, numText.implicitWidth + 14 * win.u)
                            Layout.preferredHeight: 28 * win.u
                            radius: 9 * win.u
                            color: slot.isSel ? Colors.primary : Colors.surfaceContainerHighest
                            Behavior on color { EffectsColorAnim { speed: "fast" } }

                            CustomText {
                                id: numText
                                anchors.centerIn: parent
                                content: slot.modelData
                                size: Math.round(15 * win.u)
                                weight: 700
                                customColor: slot.isSel ? Colors.primaryText : Colors.surfaceText
                            }
                        }

                        CustomText {
                            Layout.maximumWidth: slot.restW * 0.5
                            visible: win.renamingId !== slot.modelData
                            content: win.wsLabel(slot.modelData)
                            size: Math.round(16 * win.u)
                            weight: 600
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30 * win.u
                            visible: win.renamingId === slot.modelData
                            radius: 8 * win.u
                            color: Colors.surfaceContainerHighest
                            border.width: 2
                            border.color: Colors.primary

                            TextInput {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                id: renameField
                                anchors.fill: parent
                                anchors.leftMargin: 10 * win.u
                                anchors.rightMargin: 10 * win.u
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: Math.round(16 * win.u)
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
                                    size: Math.round(15 * win.u)
                                    customColor: Colors.outline
                                }
                            }
                        }

                        Repeater {
                            model: win.renamingId === slot.modelData ? [] : slot.apps

                            delegate: Image {
                                required property string modelData
                                Layout.preferredWidth: 20 * win.u
                                Layout.preferredHeight: 20 * win.u
                                source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(modelData)?.icon, "image-missing")
                                sourceSize: Qt.size(24, 24)
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        CustomText {
                            visible: win.renamingId !== slot.modelData
                            content: slot.windowList.length === 0 ? "empty"
                                : slot.windowList.length + (slot.windowList.length === 1 ? " window" : " windows")
                            size: Math.round(14 * win.u)
                            customColor: Colors.surfaceVariantText
                        }

                        Rectangle {
                            visible: slot.isActive && win.renamingId !== slot.modelData
                            Layout.preferredWidth: curText.implicitWidth + 16 * win.u
                            Layout.preferredHeight: 22 * win.u
                            radius: height / 2
                            color: "transparent"
                            border.width: Math.max(1, 1.5 * win.u)
                            border.color: Colors.tertiary

                            CustomText {
                                id: curText
                                anchors.centerIn: parent
                                content: "current"
                                size: Math.round(12 * win.u)
                                weight: 600
                                customColor: Colors.tertiary
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    readonly property var windowList: win.windowsOf(slot.modelData)
                    readonly property var apps: {
                        const seen = []
                        for (const tl of slot.windowList) {
                            const a = tl?.wayland?.appId ?? ""
                            if (a !== "" && seen.indexOf(a) === -1)
                                seen.push(a)
                            if (seen.length === 3)
                                break
                        }
                        return seen
                    }
                }
            }

            Item {
                id: topBar
                x: 64 * win.u
                y: 28 * win.u + (1 - win.out3(win.band(win.enter, 0.42, 0.82))) * -36 * win.u
                width: win.sw - 128 * win.u
                height: 60 * win.u
                opacity: win.chrome
                visible: opacity > 0.01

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
                                    if (k === Qt.Key_Left) win.stepSelection(-1, 0)
                                    else if (k === Qt.Key_Right) win.stepSelection(1, 0)
                                    else if (k === Qt.Key_Up) win.stepSelection(0, -1)
                                    else if (k === Qt.Key_Down) win.stepSelection(0, 1)
                                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                        if (win.moveMode) win.moveAllTo(win.selectedWsId)
                                        else win.goTo(win.selectedWsId)
                                    } else if (k === Qt.Key_F2) win.startRename()
                                    else if (k === Qt.Key_Escape) {
                                        if (win.moveMode) win.moveMode = false
                                        else if (win.confirmClose) win.confirmClose = false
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
                        onClicked: win.goTo(win.selectedWsId)
                    }
                }
            }

            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.sh - 50 * win.u
                spacing: 24 * win.u
                opacity: win.chrome * 0.9

                Repeater {
                    model: [
                        { keys: "← ↑ ↓ →", text: "pick" },
                        { keys: "Enter", text: "go" },
                        { keys: "Esc", text: "back" },
                        { keys: "F2", text: "rename" },
                        { keys: "", text: "type to search · drag windows between screens" }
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

                readonly property string appId: ghost.toplevel?.wayland?.appId ?? ""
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
