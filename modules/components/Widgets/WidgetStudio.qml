pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

Item {
    id: root
    anchors.fill: parent

    property real studioT: 0

    NumberAnimation {
        id: zoomIn
        target: root
        property: "studioT"
        to: 1
        duration: M3Motion.reveal.duration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.emphasizedCurve
    }

    NumberAnimation {
        id: zoomOut
        target: root
        property: "studioT"
        to: 0
        duration: M3Motion.panel.closeDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.panel.closeCurve
    }

    function takeOpenAdd() {
        if (!GlobalStates.widgetOpenAdd)
            return
        GlobalStates.widgetOpenAdd = false
        root.pop = "add"
    }

    Component.onCompleted: {
        if (GlobalStates.widgetEditMode) {
            zoomIn.start()
            root.takeOpenAdd()
        }
    }

    Connections {
        target: GlobalStates

        function onWidgetEditModeChanged() {
            zoomIn.stop()
            zoomOut.stop()
            root.pop = ""
            if (GlobalStates.widgetEditMode) {
                zoomIn.start()
                root.takeOpenAdd()
            } else {
                zoomOut.start()
            }
        }

        function onWidgetSettingsKeyChanged() {
            if (root.pop === "style" || root.pop === "options") root.pop = ""
        }
    }

    visible: root.studioT > 0.002 || surface.shown
    enabled: GlobalStates.widgetEditMode
    opacity: EditSession.peek ? 0 : 1
    Behavior on opacity { EffectsAnim { speed: "fast" } }

    readonly property real stageScale: 1
    readonly property real stageX: 0
    readonly property real stageY: 0

    Binding {
        target: GlobalStates
        property: "widgetStageScale"
        value: root.stageScale
    }

    Binding {
        target: GlobalStates
        property: "widgetStageOrigin"
        value: Qt.point(root.stageX, root.stageY)
    }

    property string pop: ""

    readonly property string selKey: GlobalStates.widgetSettingsKey

    readonly property var target: {
        const hosts = WidgetLayout.hosts
        for (let i = hosts.length - 1; i >= 0; i--)
            if (hosts[i].configKey === root.selKey)
                return hosts[i]
        return null
    }

    readonly property var dragHost: {
        const hosts = WidgetLayout.hosts
        for (let i = 0; i < hosts.length; i++)
            if (hosts[i].dragging)
                return hosts[i]
        return null
    }

    readonly property var family: root.selKey !== "" ? WidgetCatalog.familyFor(root.selKey) : null
    readonly property bool hasStyles: root.family !== null && root.family.items.length > 1
                                      && root.family.items[0].styleKey !== undefined

    readonly property var activeItem: {
        if (!root.family)
            return null
        for (let i = 0; i < root.family.items.length; i++)
            if (root.family.items[i].key === root.selKey && WidgetCatalog.isActive(root.family.items[i]))
                return root.family.items[i]
        return root.family.items[0]
    }

    readonly property string selTitle: !root.activeItem ? ""
        : root.hasStyles ? root.activeItem.label + " · " + root.family.section : root.activeItem.label
    readonly property bool locked: root.selKey !== "" && (SettingsConfig.widgets[root.selKey + "Locked"] ?? false)

    readonly property var sections: WidgetCatalog.catalog
    readonly property int sectionIndex: Math.max(0, Math.min(GlobalStates.widgetSection, root.sections.length - 1))

    readonly property string filter: GlobalStates.editAddQuery
    readonly property string needle: root.filter.trim().toLowerCase()
    readonly property bool searching: root.needle !== ""

    readonly property var rows: {
        const out = []
        if (root.searching) {
            for (let s = 0; s < root.sections.length; s++) {
                const sec = root.sections[s]
                for (let i = 0; i < sec.items.length; i++) {
                    const it = sec.items[i]
                    if (it.label.toLowerCase().indexOf(root.needle) >= 0
                        || sec.section.toLowerCase().indexOf(root.needle) >= 0)
                        out.push({ entry: it, section: sec.section })
                }
            }
            return out
        }
        const sec = root.sections[root.sectionIndex]
        for (let i = 0; i < sec.items.length; i++)
            out.push({ entry: sec.items[i], section: sec.section })
        return out
    }

    function activate(entry, size) {
        if (WidgetCatalog.isActive(entry)) {
            GlobalStates.widgetSettingsKey = entry.key
        } else if (WidgetCatalog.familyOn(entry)) {
            WidgetCatalog.selectStyle(entry)
            GlobalStates.widgetSettingsKey = entry.key
        } else {
            WidgetCatalog.place(entry, size.width, size.height)
            GlobalStates.widgetSettingsKey = entry.key
        }
        root.pop = ""
    }

    function setSpan(c, r) {
        const t = root.target
        if (!t)
            return
        const patch = {}
        patch[t.configKey + "W"] = Math.max(t.spanMin.width, Math.min(t.spanMax.width, c))
        patch[t.configKey + "H"] = Math.max(t.spanMin.height, Math.min(t.spanMax.height, r))
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function toggleLock() {
        if (root.selKey === "")
            return
        const patch = {}
        patch[root.selKey + "Locked"] = !root.locked
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function removeSelected() {
        const key = root.selKey
        root.pop = ""
        GlobalStates.widgetSettingsKey = ""
        WidgetCatalog.remove(key)
    }

    function closePop() {
        if (GlobalStates.editKeysOpen) {
            GlobalStates.editKeysOpen = false
            return true
        }
        if (homePane.row.closeAll())
            return true
        if (root.pop !== "") {
            root.pop = ""
            return true
        }
        return false
    }

    function toggleAdd() {
        if (root.pop === "add") {
            root.pop = ""
            return
        }
        GlobalStates.widgetSettingsKey = ""
        root.pop = "add"
    }

    readonly property real homeY: root.height - GlobalStates.editBottomInset - 56 - 52
    readonly property real floorY: root.height - 90

    readonly property string surfMode: root.pop === "add" ? "add"
        : root.pop === "look" ? "look"
        : root.target !== null ? (root.pop === "style" && root.hasStyles ? "style"
            : root.pop === "options" && root.target.optionsComponent !== null ? "options" : "widget")
        : "home"

    function nearTarget(w, h) {
        const t = root.target
        const tx = root.stageX + t.x * root.stageScale
        const ty = root.stageY + t.y * root.stageScale
        const tw = t.width * root.stageScale
        const th = t.height * root.stageScale
        const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v))
        const cx = clamp(tx + tw / 2 - w / 2, 12, root.width - w - 12)
        if (ty + th + 18 + h <= root.floorY)
            return { x: cx, y: ty + th + 18, side: "top", at: tx + tw / 2 }
        if (ty - 18 - h >= 12)
            return { x: cx, y: ty - 18 - h, side: "bottom", at: tx + tw / 2 }
        const cy = clamp(ty + th / 2 - h / 2, 12, root.floorY - h)
        if (tx + tw + 18 + w <= root.width - 12)
            return { x: tx + tw + 18, y: cy, side: "left", at: ty + th / 2 }
        if (tx - 18 - w >= 12)
            return { x: tx - 18 - w, y: cy, side: "right", at: ty + th / 2 }
        return { x: cx, y: clamp(ty + th + 18, 12, root.floorY - h), side: "", at: 0 }
    }

    readonly property var surfGoal: {
        const m = root.surfMode
        const w = surface.paneW
        const h = surface.paneH
        if (m === "home")
            return { x: (root.width - w) / 2, y: root.homeY, side: "", at: 0 }
        if (m === "look")
            return { x: (root.width - w) / 2, y: root.homeY + 56 - h, side: "", at: 0 }
        if (m === "add")
            return { x: (root.width - w) / 2, y: root.height - 58 - 20 - h, side: "", at: 0 }
        return root.nearTarget(w, h)
    }

    readonly property rect surfOrigin: {
        const w = homePane.implicitWidth * 0.6
        return Qt.rect((root.width - w) / 2, root.homeY + 40, w, 4)
    }

    function undo() { EditSession.undo() }
    function redo() { EditSession.redo() }

    MouseArea {
        anchors.fill: parent
        visible: root.pop !== "" || homePane.row.moreOpen
        onClicked: {
            root.pop = ""
            homePane.row.moreOpen = false
        }
    }

    Item {
        id: guides
        anchors.fill: parent
        visible: root.dragHost !== null

        readonly property var lines: {
            const d = root.dragHost
            if (!d)
                return { v: [], h: [], gaps: [] }
            const L = d.landing
            const a = { l: L.x, r: L.x + d.width, t: L.y, b: L.y + d.height,
                        cx: L.x + d.width / 2, cy: L.y + d.height / 2 }
            const v = [], h = [], gaps = []
            let gapR = null, gapL = null
            const hosts = WidgetLayout.hosts
            for (let i = 0; i < hosts.length; i++) {
                const o = hosts[i]
                if (o === d || !o.visible)
                    continue
                const b = { l: o.homeX, r: o.homeX + o.width, t: o.homeY, b: o.homeY + o.height,
                            cx: o.homeX + o.width / 2, cy: o.homeY + o.height / 2 }
                for (const ka of ["l", "r", "cx"])
                    for (const kb of ["l", "r", "cx"])
                        if (Math.abs(a[ka] - b[kb]) < 1 && v.indexOf(a[ka]) < 0) v.push(a[ka])
                for (const ka of ["t", "b", "cy"])
                    for (const kb of ["t", "b", "cy"])
                        if (Math.abs(a[ka] - b[kb]) < 1 && h.indexOf(a[ka]) < 0) h.push(a[ka])
                const overlapY = a.t < b.b && b.t < a.b
                if (overlapY && b.l >= a.r && (gapR === null || b.l - a.r < gapR.w))
                    gapR = { x: a.r, w: b.l - a.r, y: (Math.max(a.t, b.t) + Math.min(a.b, b.b)) / 2 }
                if (overlapY && b.r <= a.l && (gapL === null || a.l - b.r < gapL.w))
                    gapL = { x: b.r, w: a.l - b.r, y: (Math.max(a.t, b.t) + Math.min(a.b, b.b)) / 2 }
            }
            const mid = WidgetSizes.screenSize
            if (Math.abs(a.cx - mid.x / 2) < 1 && v.indexOf(a.cx) < 0) v.push(a.cx)
            if (Math.abs(a.cy - mid.y / 2) < 1 && h.indexOf(a.cy) < 0) h.push(a.cy)
            if (gapR && gapR.w <= 240) gaps.push(gapR)
            if (gapL && gapL.w <= 240) gaps.push(gapL)
            return { v: v, h: h, gaps: gaps }
        }

        Repeater {
            model: guides.lines.v
            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                required property real modelData
                x: root.stageX + modelData * root.stageScale - 0.75
                width: 1.5
                height: guides.height
                color: Qt.alpha(Colors.tertiary, 0.85)
            }
        }

        Repeater {
            model: guides.lines.h
            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                required property real modelData
                y: root.stageY + modelData * root.stageScale - 0.75
                height: 1.5
                width: guides.width
                color: Qt.alpha(Colors.tertiary, 0.85)
            }
        }

        Repeater {
            model: guides.lines.gaps
            Item {
                id: gapMark
                required property var modelData
                x: root.stageX + modelData.x * root.stageScale
                y: root.stageY + modelData.y * root.stageScale
                width: modelData.w * root.stageScale

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    width: parent.width
                    height: 1.5
                    color: Colors.tertiary
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    width: gapText.implicitWidth + 14
                    height: 20
                    radius: 8
                    color: Colors.tertiary

                    CustomText {
                        id: gapText
                        anchors.centerIn: parent
                        content: Math.round(gapMark.modelData.w)
                        size: 11
                        weight: 700
                        customColor: Colors.tertiaryText
                    }
                }
            }
        }
    }

    EditSurface {
        id: surface
        anchors.fill: parent
        z: 2
        open: GlobalStates.widgetEditMode
        zone: "desktop"
        mode: root.surfMode
        hidden: root.surfMode !== "home" && root.surfMode !== "add" && root.surfMode !== "look"
            && (root.dragHost !== null || (root.target !== null && root.target.resizing))
        origin: root.surfOrigin
        goalX: root.surfGoal.x
        goalY: root.surfGoal.y
        notchSide: root.surfGoal.side
        notchAt: root.surfGoal.at

        WidgetPaneHome {
            id: homePane
            host: root
        }
        WidgetPaneLook {
            host: root
        }
        WidgetPaneWidget {
            host: root
        }
        WidgetPaneStyle {
            host: root
        }
        WidgetPaneOptions {
            host: root
            maxHeight: root.height * 0.6
        }
        WidgetPaneAdd {
            host: root
            maxWidth: Math.min(1180, root.width - 64)
        }
    }

    readonly property bool homeSettled: root.surfMode === "home" && surface.settled

    EditHistoryCard {
        z: 5
        open: homePane.row.historyOpen && GlobalStates.widgetEditMode && root.surfMode === "home"
        x: Math.max(12, Math.min(root.width - width - 12, surface.rect.x + surface.rect.width / 2 - width / 2))
        y: surface.rect.y - height - 10
        onPicked: homePane.row.historyOpen = false
    }

    EditMoreMenu {
        z: 6
        open: homePane.row.moreOpen && GlobalStates.widgetEditMode && root.surfMode === "home"
        x: Math.max(12, Math.min(root.width - width - 12, surface.rect.x + homePane.row.x + homePane.row.moreX - width / 2))
        y: surface.rect.y - height - 10
        entries: [
            { key: "keys", icon: "keyboard", label: "Keys and shortcuts", keys: "?" },
            { key: "peek", icon: "visibility", label: "Peek at the result", keys: "hold Space", hold: true },
            { key: "settings", icon: "tune", label: "Widget settings", external: true }
        ]
        onPicked: key => {
            homePane.row.moreOpen = false
            if (key === "keys") {
                GlobalStates.editKeysOpen = !GlobalStates.editKeysOpen
            } else if (key === "settings") {
                GlobalStates.closeEdit()
                GlobalStates.settingsPage = 3
                GlobalStates.settingsOpen = true
            }
        }
    }

    EditFirstTip {
        z: 4
        desktop: true
        allowed: GlobalStates.widgetEditMode && root.homeSettled && GlobalStates.widgetSettingsKey === "" && root.pop === ""
            && !homePane.row.historyOpen && !homePane.row.moreOpen
        x: Math.max(12, Math.min(root.width - width - 12, root.width / 2 - width / 2))
        y: root.homeY - height - 14
    }

    EditKeysSheet {
        z: 400
        desktop: true
    }
}
