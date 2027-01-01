pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

EditKit.Card {
    id: stageCard

    required property Item host

    readonly property var panel: stageCard.host.panelOf(stageCard.host.sel)
    readonly property string kind: stageCard.panel ? stageCard.panel.kind : ""
    readonly property var spec: stageCard.kind !== "" ? BarLayout.panelSpecs[stageCard.kind] ?? null : null
    readonly property var styleOpt: {
        const map = { wallpaper: ["wallpaper", "style"], clipboard: ["clipboard", "style"],
                      calendar: ["clock", "panel"], weather: ["weather", "panelStyle"], osd: ["osd", "style"],
                      notifPopup: ["popups", "look"] }
        const m = map[stageCard.kind]
        if (!m) return null
        const s = BarLayout.specFor(m[0], m[1])
        return s && s.choices ? { item: m[0], key: m[1], spec: s } : null
    }
    readonly property string opener: stageCard.panel ? stageCard.host.hostText(stageCard.panel) : ""
    readonly property bool hostMissing: stageCard.panel !== null && stageCard.host.hostOf(stageCard.panel).type === "none"
    readonly property bool momentary: stageCard.kind === "notifPopup" || stageCard.kind === "osd"

    readonly property var placeChoices: {
        switch (stageCard.kind) {
        case "launcher":
            return [{ value: "item", label: "Apps item", icon: "apps" }, { value: "block", label: "Apps widget", icon: "view_column" },
                    { value: "center", label: "Centre", icon: "center_focus_strong" }]
        case "wallpaper":
        case "clipboard":
            return [{ value: "dock", label: "Item or edge", icon: "dock_to_bottom" }, { value: "center", label: "Centre panel", icon: "center_focus_strong" }]
        case "notifPopup":
            return [{ value: "item", label: "Popups item", icon: "notifications_active" }, { value: "bell", label: "The bell", icon: "notifications" }]
        case "osd":
            return [{ value: "item", label: "OSD item", icon: "volume_up" }, { value: "sys", label: "Edge centre", icon: "dock_to_bottom" }]
        }
        return []
    }

    readonly property string placeValue: {
        const gen = SettingsConfig.general ?? {}
        switch (stageCard.kind) {
        case "launcher": return ServiceLauncher.position
        case "wallpaper": return (gen.wallpaperPanelMode ?? "dock") === "center" ? "center" : "dock"
        case "clipboard": return (gen.clipboardPanelMode ?? "dock") === "center" ? "center" : "dock"
        case "notifPopup":
            return BarLayout.isPlaced("popups") ? "item" : "bell"
        case "osd": return BarLayout.osdHostItem !== "" ? "item" : "sys"
        }
        return ""
    }

    function placeNear(id, near) {
        const real = BarLayout.allBlocks.filter(b => b.id !== "__sys")
        const hit = real.find(b => b.items.some(i => BarLayout.baseId(i) === near))
        const blk = hit ?? real.find(b => b.edge === BarLayout.sysEdge) ?? real[0]
        if (!blk)
            return
        const at = hit ? hit.items.findIndex(i => BarLayout.baseId(i) === near) + 1 : blk.items.length
        Qt.callLater(() => BarLayout.moveItem(id, blk.id, at))
    }

    function place(v) {
        switch (stageCard.kind) {
        case "launcher":
            BarLayout.setOption("launcher", "position", v)
            if (v !== "center" && !BarLayout.isPlaced("launcher"))
                stageCard.placeNear("launcher", "dockApps")
            return
        case "wallpaper":
        case "clipboard":
            BarLayout.setOption(stageCard.kind, "place", v)
            return
        case "notifPopup":
            if (v === "item") {
                if (!BarLayout.isPlaced("popups"))
                    stageCard.placeNear("popups", "notifications")
                return
            }
            if (BarLayout.isPlaced("popups"))
                Qt.callLater(() => BarLayout.hideItem("popups"))
            return
        case "osd":
            if (v === "item") {
                if (BarLayout.osdHostItem === "")
                    stageCard.placeNear("osd", "volume")
            } else if (BarLayout.osdHostItem !== "") {
                const id = BarLayout.osdHostItem
                Qt.callLater(() => BarLayout.hideItem(id))
            }
            return
        }
    }

    readonly property bool wanted: stageCard.host.editing && stageCard.host.stage && !stageCard.host.drawerShown
    readonly property var panelOpts: {
        const map = { launcher: ["launcher", ["sort", "radius", "hModes", "calc", "run", "emoji", "windows"]],
                      notifPopup: ["popups", ["look", "timeout", "cards", "group", "sticky"]],
                      dashboard: ["dashboard", ["window", "clock", "hSections", "profile", "toggles", "sliders", "media", "stats"]] }
        const m = map[stageCard.kind]
        if (!m) return null
        const specs = m[1].map(k => k === "hSections" ? { key: k, label: "Sections", type: "heading" } : BarLayout.specFor(m[0], k)).filter(s => !!s)
        return specs.length ? { item: m[0], specs: specs } : null
    }
    readonly property string cornerEdge: {
        if (!stageCard.panel || stageCard.momentary)
            return ""
        const h = stageCard.host.hostOf(stageCard.panel)
        if (h.type === "sys")
            return BarLayout.sysEdge
        if (h.type !== "item")
            return ""
        const b = stageCard.host.blockOfItem(h.item)
        return b ? b.edge : ""
    }
    readonly property real cornerOwn: BarLayout.panelRadius(stageCard.kind)
    readonly property real cornerEdgeR: stageCard.cornerEdge !== "" ? (BarLayout.edge(stageCard.cornerEdge).radius ?? 18) : 18
    readonly property bool defaultLeft: stageCard.host.insetLeft !== stageCard.host.insetRight
        ? stageCard.host.insetLeft < stageCard.host.insetRight : stageCard.host.previewRight
    readonly property bool goalLeft: stageCard.host.stageSide !== "" ? stageCard.host.stageSide === "left" : stageCard.defaultLeft
    readonly property real minW: 300
    readonly property real maxW: 360
    readonly property real goalW: Math.min(stageCard.maxW, Math.max(stageCard.minW, stageCard.host.stageRoom))
    property string sidePage: ""
    property var sideSpec: null
    property var sectionSpec: null
    property string specBack: ""
    onKindChanged: stageCard.sidePage = ""
    onWantedChanged: if (!stageCard.wanted) stageCard.sidePage = ""

    function openPage(page, spec) {
        if (page === "section")
            stageCard.sectionSpec = spec
        if (page === "spec") {
            stageCard.specBack = stageCard.sidePage === "section" ? "section" : ""
            stageCard.sideSpec = spec
        }
        stageCard.sidePage = page
    }

    function goBack() {
        stageCard.sidePage = stageCard.sidePage === "spec" ? stageCard.specBack : ""
    }
    property bool onLeft: true
    property real cardW: 400
    readonly property bool moving: stageCard.wanted && stageCard.onLeft !== stageCard.goalLeft
    property real fade: stageCard.wanted && !stageCard.moving && !stageCard.host.stageHold ? 1 : 0
    Behavior on fade { EffectsAnim { speed: "fast" } }

    function settle() {
        stageCard.onLeft = stageCard.goalLeft
        stageCard.cardW = stageCard.goalW
    }

    onFadeChanged: if (stageCard.fade === 0) stageCard.settle()
    onGoalLeftChanged: if (stageCard.fade === 0) stageCard.settle()
    onGoalWChanged: if (stageCard.fade === 0 || !stageCard.moving) stageCard.cardW = stageCard.goalW
    Component.onCompleted: stageCard.settle()

    visible: stageCard.wanted && stageCard.fade > 0.01
    opacity: stageCard.fade
    x: stageCard.onLeft ? stageCard.host.insetLeft + 16 : stageCard.host.width - width - stageCard.host.insetRight - 16
    y: (stageCard.host.surfTop && stageCard.host.surfTop.present ? stageCard.host.surfTop.thickness : 0) + 40
    width: stageCard.cardW
    Behavior on width {
        enabled: stageCard.fade > 0.99
        SpatialAnim { speed: "move" }
    }
    readonly property real floorY: stageCard.host.height
        - (stageCard.host.surfBottom && stageCard.host.surfBottom.visible && stageCard.host.surfBottom.present
           ? stageCard.host.surfBottom.thickness : 0) - 56
    height: Math.max(120, Math.min(stageBody.implicitHeight + 36, stageCard.floorY - stageCard.y))
    Behavior on height {
        enabled: stageCard.fade > 0.99
        SpatialAnim { speed: "move" }
    }
    radius: 28
    clip: true

    Flickable {
        id: stageFlick
        anchors.fill: parent
        anchors.topMargin: 18
        anchors.bottomMargin: 18
        contentWidth: width
        contentHeight: stageBody.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        clip: true

    ColumnLayout {
        id: stageBody
        x: 18
        width: stageFlick.width - 36
        spacing: 0

    EditPager {
        id: stagePager
        Layout.fillWidth: true
        host: stageCard
        page: stageCard.sidePage

    EditPage {
        name: ""
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 2
            spacing: 12

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: 15
                color: Colors.primaryContainer

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: stageCard.panel ? stageCard.panel.icon : "web_asset"
                    iconSize: 24
                    fill: 1
                    customColor: Colors.primaryContainerText
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 100000
                spacing: 0
                CustomText {
                    Layout.fillWidth: true
                    content: stageCard.panel ? stageCard.panel.label + " panel" : "Panels"
                    elide: Text.ElideRight
                    size: 17
                    weight: 600
                }
                CustomText {
                    Layout.fillWidth: true
                    content: stageCard.hostMissing ? "Its item isn't placed, so nothing to preview"
                        : stageCard.momentary ? "Send a test to see where it appears"
                        : stageCard.spec && !stageCard.spec.fitOnly ? "Open live · drag its edges to resize" : "Open live"
                    size: 12
                    elide: Text.ElideRight
                    customColor: Colors.surfaceVariantText
                }
            }

            EditKit.Pill {
                icon: "close"
                box: 38
                tip: "Close · Esc"
                onClicked: stageCard.host.editor.panelStage = false
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            EditListRow {
                icon: "swap_horiz"
                label: "Panel"

                EditDropdown {
                    maxW: 160
                    options: stageCard.host.panelList.map(p => ({ value: p.item, label: p.label }))
                    current: stageCard.panel ? stageCard.panel.item : ""
                    onPicked: v => stageCard.host.openStage(v)
                }
            }
            EditListRow {
                visible: stageCard.styleOpt !== null
                icon: "palette"
                label: "Style"

                EditDropdown {
                    options: stageCard.styleOpt ? stageCard.styleOpt.spec.choices : []
                    current: stageCard.styleOpt ? BarLayout.opt(stageCard.styleOpt.item, stageCard.styleOpt.key) : undefined
                    onPicked: v => {
                        BarLayout.setOption(stageCard.styleOpt.item, stageCard.styleOpt.key, v)
                        if (stageCard.kind === "dashboard" && BarLayout.panelW("dashboard") < 720)
                            BarLayout.setPanelSize("dashboard", 980, -1)
                    }
                }
            }
            EditListRow {
                visible: stageCard.placeChoices.length > 0
                icon: "open_in_full"
                label: "Opens"

                EditDropdown {
                    options: stageCard.placeChoices
                    current: stageCard.placeValue
                    onPicked: v => stageCard.place(v)
                }
            }
            EditListRow {
                visible: stageCard.spec !== null || stageCard.cornerEdge !== ""
                icon: "aspect_ratio"
                label: stageCard.spec !== null ? "Size and corners" : "Corners"
                value: stageCard.spec !== null
                    ? BarLayout.panelW(stageCard.kind) + " × " + (BarLayout.panelH(stageCard.kind) < 0 ? "fit" : BarLayout.panelH(stageCard.kind))
                    : (stageCard.cornerOwn >= 0 ? Math.round(stageCard.cornerOwn) + " px" : "Like the bar")
                nav: true
                onClicked: stageCard.openPage("size", null)
            }
        }

        EditSpecList {
            visible: stageCard.panelOpts !== null
            instanceId: stageCard.panelOpts ? stageCard.panelOpts.item : ""
            specs: stageCard.panelOpts ? stageCard.panelOpts.specs : []
            foldAt: 3
            onOpenSection: spec => stageCard.openPage("section", spec)
            onOpenSpec: spec => stageCard.openPage("spec", spec)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: stageCard.momentary

            M3Button {
                Layout.fillWidth: true
                icon: stageCard.kind === "osd" ? "volume_up" : "send"
                label: stageCard.kind === "osd" ? "Show volume" : "Test popup"
                onClicked: stageCard.kind === "osd" ? BarLayout.testOsd("volume") : BarLayout.testPopup(false)
            }
            M3Button {
                Layout.fillWidth: true
                variant: "tonal"
                icon: stageCard.kind === "osd" ? "brightness_6" : "priority_high"
                label: stageCard.kind === "osd" ? "Show brightness" : "Urgent one"
                onClicked: stageCard.kind === "osd" ? BarLayout.testOsd("brightness") : BarLayout.testPopup(true)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            EditListRow {
                visible: stageCard.panel !== null
                icon: "ads_click"
                label: "Opens from"
                sub: stageCard.hostMissing ? "Drag the handle onto a block" : stageCard.opener

                Rectangle {
                    id: grabPin
                    implicitWidth: grabRow.implicitWidth + 22
                    implicitHeight: 36
                    radius: grabArea.pressed ? 12 : 18
                    color: grabArea.containsMouse ? Colors.primary : Colors.primaryContainer
                    Behavior on color { EffectsColorAnim { speed: "fast" } }
                    Behavior on radius { SpatialAnim { speed: "fast" } }

                    RowLayout {
                        id: grabRow
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialIconSymbol {
                            content: "drag_indicator"
                            iconSize: 18
                            customColor: grabArea.containsMouse ? Colors.primaryText : Colors.primaryContainerText
                        }
                        MaterialIconSymbol {
                            content: stageCard.panel ? stageCard.panel.icon : ""
                            iconSize: 16
                            customColor: grabArea.containsMouse ? Colors.primaryText : Colors.primaryContainerText
                        }
                    }

                    MouseArea {
                        id: grabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real sx: 0
                        property real sy: 0
                        property bool live: false

                        onPressed: mouse => {
                            grabArea.sx = mouse.x
                            grabArea.sy = mouse.y
                        }
                        onPositionChanged: mouse => {
                            if (!grabArea.pressed)
                                return
                            const sp = grabArea.mapToItem(null, mouse.x, mouse.y)
                            if (!grabArea.live && Math.hypot(mouse.x - grabArea.sx, mouse.y - grabArea.sy) > 6) {
                                grabArea.live = true
                                stageCard.host.startPinDrag(stageCard.panel, sp.x, sp.y, 28)
                            } else if (grabArea.live) {
                                stageCard.host.editor.update(sp.x, sp.y)
                            }
                        }
                        onReleased: {
                            if (!grabArea.live)
                                return
                            grabArea.live = false
                            stageCard.host.finishPinDrag(stageCard.panel)
                        }
                        onCanceled: {
                            if (!grabArea.live)
                                return
                            grabArea.live = false
                            stageCard.host.editor.cancel()
                        }
                    }

                    CustomToolTip { content: "Drag onto any block to open this panel from there"; visible: grabArea.containsMouse && !grabArea.pressed }
                }
            }
            EditListRow {
                id: stageMore
                visible: stageCard.panel !== null && stageCard.host.sel !== ""
                icon: "tune"
                accent: true
                label: (BarLayout.entry(stageCard.host.sel) ? BarLayout.entry(stageCard.host.sel).label + " item" : "Item") + " settings"
                nav: true
                onClicked: {
                    stageCard.host.editor.drawerFrom = stageMore.mapToItem(stageCard.host, 0, 0, stageMore.width, stageMore.height)
                    stageCard.host.editor.drawerMode = "options"
                }
            }
        }
    }

    EditPage {
        name: "size"
        title: stageCard.spec !== null ? "Size and corners" : "Corners"
        canReset: true
        resetLabel: "Default"
        onReset: {
            if (stageCard.spec !== null)
                BarLayout.clearPanelSize(stageCard.kind)
            BarLayout.setPanelRadius(stageCard.kind, -1)
        }

        EditListRow {
            visible: stageCard.spec !== null && stageCard.spec.minW !== stageCard.spec.maxW
            icon: "photo_size_select_large"
            label: "Preset"

            EditDropdown {
                readonly property var presets: stageCard.spec !== null ? BarLayout.panelPresets(stageCard.kind) : []
                options: presets
                current: {
                    const hit = presets.find(p => BarLayout.presetActive(stageCard.kind, p.value))
                    return hit ? hit.value : ""
                }
                fallback: "Custom"
                onPicked: v => BarLayout.applyPreset(stageCard.kind, v)
            }
        }

        Repeater {
            model: stageCard.spec && !stageCard.spec.fitOnly ? [
                { key: "w", label: "Width", icon: "width", min: stageCard.spec.minW, max: stageCard.spec.maxW, auto: false },
                { key: "h", label: "Height", icon: "height", min: stageCard.spec.minH, auto: stageCard.spec.autoH === true || stageCard.spec.defH < 0,
                  max: Math.max(stageCard.spec.minH, Math.min(stageCard.spec.maxH, stageCard.host.height)) }
            ] : []

            EditListRow {
                id: sizeRow
                required property var modelData
                readonly property real cur: sizeRow.modelData.key === "w" ? BarLayout.panelW(stageCard.kind) : BarLayout.panelH(stageCard.kind)
                readonly property bool isAuto: sizeRow.modelData.auto && sizeRow.cur < 0
                icon: sizeRow.modelData.icon
                label: sizeRow.modelData.label

                EditStepper {
                    boxWidth: 124
                    boxColor: Colors.surfaceContainerHighest
                    value: sizeRow.isAuto ? sizeRow.modelData.min : Math.round(sizeRow.cur)
                    from: sizeRow.modelData.min
                    to: sizeRow.modelData.max
                    stepSize: 10
                    canAuto: !!sizeRow.modelData.auto
                    autoBelow: true
                    isAuto: sizeRow.isAuto
                    autoText: "Fit"
                    onPicked: v => {
                        const k = stageCard.kind
                        if (sizeRow.modelData.key === "w")
                            BarLayout.setPanelSize(k, v, BarLayout.panelH(k))
                        else
                            BarLayout.setPanelSize(k, BarLayout.panelW(k), v)
                    }
                    onAutoPicked: {
                        const k = stageCard.kind
                        BarLayout.setPanelSize(k, BarLayout.panelW(k), -1)
                    }
                }
            }
        }

        EditListRow {
            visible: stageCard.cornerEdge !== ""
            icon: "rounded_corner"
            label: "Corners"

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: stageCard.cornerOwn >= 0 ? stageCard.cornerOwn : 0
                from: 0
                to: 40
                stepSize: 1
                canAuto: true
                autoBelow: true
                isAuto: stageCard.cornerOwn < 0
                autoText: "Bar · " + Math.round(stageCard.cornerEdgeR)
                onPicked: v => BarLayout.setPanelRadius(stageCard.kind, v)
                onAutoPicked: BarLayout.setPanelRadius(stageCard.kind, -1)
            }
        }
    }

    EditPage {
        name: "section"
        title: stageCard.sectionSpec ? String(stageCard.sectionSpec.label ?? "") : ""

        EditSpecList {
            instanceId: stageCard.panelOpts ? stageCard.panelOpts.item : ""
            specs: stageCard.panelOpts ? stageCard.panelOpts.specs : []
            section: stageCard.sectionSpec ? stageCard.sectionSpec.key : "-"
            onOpenSpec: spec => stageCard.openPage("spec", spec)
        }
    }

    EditPage {
        name: "spec"
        depth: stageCard.specBack === "" ? 1 : 2
        back: stageCard.specBack
        title: stageCard.sideSpec ? String(stageCard.sideSpec.label ?? "") : ""

        ShapePicker {
            Layout.fillWidth: true
            visible: !!stageCard.sideSpec && stageCard.sideSpec.type === "shape"
            columns: 5
            centered: true
            showAuto: false
            selected: stageCard.sideSpec && stageCard.panelOpts && stageCard.sideSpec.type === "shape"
                ? String(BarLayout.opt(stageCard.panelOpts.item, stageCard.sideSpec.key) ?? "") : ""
            onPicked: name => BarLayout.setOption(stageCard.panelOpts.item, stageCard.sideSpec.key, name)
        }
    }
    }
    }
    }
}
