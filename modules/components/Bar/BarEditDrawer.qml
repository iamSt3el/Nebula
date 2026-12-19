import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

Item {
    id: drawer

    property QtObject editor: null
    property Item chrome: null
    property bool alive: false
    property string sidePage: ""
    property var sideSpec: null
    property var sectionSpec: null
    property string specBack: ""
    property string returnItem: ""
    property bool closing: false
    onAliveChanged: if (!drawer.alive) drawer.sidePage = ""
    onSelectedChanged: drawer.sidePage = ""
    onTabChanged: drawer.sidePage = ""
    onEdgeSideChanged: if (drawer.sidePage === "fine") drawer.sidePage = ""
    readonly property var selEntry: BarLayout.entry(drawer.selected)
    readonly property var selMargin: BarLayout.marginsFor(drawer.selected)
    readonly property string lookSummary: {
        const t = drawer.itemTint
        const tint = t === "none" ? "No tint" : (t === "surfaceText" ? "Neutral" : t.charAt(0).toUpperCase() + t.slice(1)) + " tint"
        const size = drawer.iconSizable ? (drawer.itemIconSize > 0 ? Math.round(drawer.itemIconSize) + " px" : "auto size") : ""
        return size !== "" ? tint + " · " + size : tint
    }

    function openPage(page, spec) {
        if (page === "section")
            drawer.sectionSpec = spec
        if (page === "spec") {
            drawer.specBack = drawer.sidePage === "section" ? "section" : ""
            drawer.sideSpec = spec
        }
        drawer.sidePage = page
    }

    function backOf(page) {
        return page === "itemshape" ? "look" : page === "spec" ? drawer.specBack : ""
    }

    function goBack() {
        drawer.sidePage = drawer.backOf(drawer.sidePage)
    }

    function shapeName(name) {
        if (name === "" || name === "none")
            return "None"
        const words = name.replace(/([A-Z0-9]+)/g, " $1").trim().toLowerCase()
        return words.charAt(0).toUpperCase() + words.slice(1)
    }
    property real maxHeight: 600
    property string tab: "add"
    property string edgeSide: "top"
    readonly property var edgeCfg: BarLayout.edge(drawer.edgeSide)
    readonly property var edgeBlocks: BarLayout.allBlocks.filter(b => b.edge === drawer.edgeSide)
    readonly property string edgePanels: {
        const own = BarLayout.edgePanels(drawer.edgeSide)
        if (own !== "")
            return own
        const styles = drawer.edgeBlocks.filter(b => BarLayout.ownPanels(b.id) === "")
            .map(b => BarLayout.panelStyleFor(b.id, drawer.edgeSide, BarLayout.blockShape(b.id, drawer.edgeSide)))
        return styles.length > 0 && styles.every(v => v === styles[0]) ? styles[0] : ""
    }
    readonly property int panelOverrides: BarLayout.edgeOverrides(drawer.edgeSide, "panels").length
    readonly property int gapOverrides: BarLayout.edgeOverrides(drawer.edgeSide, "panelGap").length

    Connections {
        target: drawer.editor
        ignoreUnknownSignals: true
        function onSelectedBlockChanged() {
            const b = drawer.editor && drawer.editor.selectedBlock !== "" ? BarLayout.blockById(drawer.editor.selectedBlock) : null
            if (b && b.edge)
                drawer.edgeSide = b.edge
        }
    }

    readonly property bool dragOut: !!drawer.editor && drawer.editor.mode !== ""
        && (drawer.editor.fromBlock !== "" || (drawer.editor.mode === "app" && drawer.editor.appPinned))
    readonly property bool hiding: drawer.dragOut && drawer.editor.overDrawer
    property string selected: ""
    readonly property string liveSelected: drawer.editor ? drawer.editor.selectedItem : ""
    onLiveSelectedChanged: {
        if (drawer.liveSelected !== "")
            drawer.returnItem = ""
        Qt.callLater(drawer.applySelected)
    }

    function backToItem() {
        const e = drawer.editor
        const id = drawer.returnItem
        drawer.returnItem = ""
        if (!e || id === "")
            return
        e.selectedItem = id
        e.drawerMode = "options"
    }

    Connections {
        target: drawer.editor
        ignoreUnknownSignals: true
        function onDrawerModeChanged() {
            const e = drawer.editor
            if (!e)
                return
            if (e.drawerMode === "" && drawer.returnItem !== "") {
                const id = drawer.returnItem
                drawer.returnItem = ""
                e.selectedItem = id
            } else if (e.drawerMode !== "settings") {
                drawer.returnItem = ""
            }
        }
    }
    function applySelected() {
        if (!drawer.closing)
            drawer.selected = drawer.liveSelected
    }
    readonly property bool itemPage: drawer.selected !== ""
    readonly property bool dashPage: false
    readonly property bool loose: drawer.itemPage && !BarLayout.isPlaced(drawer.selected)
    readonly property bool anchorPage: drawer.itemPage && !drawer.dashPage && BarLayout.isAnchorItem(drawer.selected)
    readonly property bool osdPage: drawer.anchorPage && BarLayout.baseId(drawer.selected) === "osd"
    readonly property bool chromeless: drawer.dashPage || drawer.loose || drawer.anchorPage
    readonly property string itemTint: drawer.dashPage ? "none"
        : BarLayout.itemStyle(drawer.selected, "tint", "none")
    readonly property string itemShape: drawer.dashPage ? "none"
        : BarLayout.chipShape(drawer.selected)
    property real previewW: 0
    property real previewH: 0
    property bool previewSizable: false
    readonly property bool iconSizable: !drawer.chromeless && drawer.previewSizable
    readonly property real itemIconSize: drawer.dashPage ? 0
        : BarLayout.itemStyle(drawer.selected, "iconSize", 0)
    readonly property bool iconItem: !drawer.dashPage
        && BarLayout.iconOnly(drawer.previewW, drawer.previewH)
    readonly property bool shapedChip: drawer.iconItem && drawer.itemShape !== "none"
    readonly property bool splitItem: !drawer.dashPage && drawer.selected !== "" && BarLayout.inSplit(drawer.selected)
    readonly property bool chipStyled: drawer.itemTint !== "none" || drawer.splitItem
    readonly property bool ownShape: {
        const s = drawer.selected !== "" ? BarLayout.specFor(drawer.selected, "shape") : null
        return !!s && s.type === "shape" && (!s.onlyIf || s.onlyIf.values.indexOf(drawer.optValue(s.onlyIf.key)) >= 0)
    }
    readonly property bool rotatable: !drawer.chromeless && drawer.selected !== "" && (drawer.shapedChip
        || (({ cpu: ["shape"], memory: ["shape"], gpu: ["shape"], temperature: ["shape"], battery: ["shape", "fill"],
               volume: ["cookie", "fill"], brightness: ["cookie", "fill"] })[BarLayout.baseId(drawer.selected)] ?? []).indexOf(drawer.optValue("style")) >= 0)
    readonly property color plateFill: {
        const b = drawer.splitItem ? BarLayout.blockOfItem(drawer.selected) : null
        const t = b ? BarLayout.blockStyle(b.id, "tint", "none") : "none"
        return t === "none" ? Colors.surface : Qt.tint(Colors.surface, Qt.alpha(BarLayout.roleColor(t), 0.22))
    }
    readonly property bool groupPage: !drawer.dashPage && drawer.selected !== ""
        && BarLayout.isGroup(drawer.selected)
    readonly property var groupMembers: drawer.groupPage ? BarLayout.groupMembers(drawer.selected) : []
    readonly property var groupCandidates: {
        if (!drawer.groupPage)
            return []
        const out = []
        for (const e of BarLayout.catalog) {
            if (e.id === "group")
                continue
            if (drawer.groupMembers.indexOf(e.id) >= 0)
                continue
            if (!e.multi && BarLayout.hiddenItems.indexOf(e.id) < 0)
                continue
            out.push(e.id)
        }
        return out
    }

    readonly property var tintChoices: [
        { value: "none",        label: "None" },
        { value: "primary",     label: "Primary" },
        { value: "secondary",   label: "Secondary" },
        { value: "tertiary",    label: "Tertiary" },
        { value: "surfaceText", label: "Neutral" }
    ]

    function optValue(key) {
        return BarLayout.opt(drawer.selected, key)
    }

    function setOptValue(key, value) {
        BarLayout.setOption(drawer.selected, key, value)
    }

    function optList(key) {
        const v = drawer.optValue(key)
        return v && typeof v.length === "number" ? Array.prototype.slice.call(v).filter(x => typeof x === "string") : []
    }

    function optListAdd(key, v) {
        const l = drawer.optList(key)
        if (l.indexOf(v) < 0)
            drawer.setOptValue(key, l.concat([v]))
    }

    function optListRemove(key, v) {
        drawer.setOptValue(key, drawer.optList(key).filter(x => x !== v))
    }

    visible: drawer.alive
    readonly property real liveHeight: Math.min(contentLoader.item ? contentLoader.item.contentHeight : 0, drawer.maxHeight)
    onLiveHeightChanged: Qt.callLater(drawer.applyHeight)
    function applyHeight() {
        if (!drawer.closing)
            drawer.height = drawer.liveHeight
    }
    Behavior on height {
        enabled: drawer.alive && !drawer.closing && morph.settled
        SpatialAnim { speed: "default" }
    }
    Component.onCompleted: {
        drawer.selected = drawer.liveSelected
        drawer.height = drawer.liveHeight
    }

    property rect fromAbs: Qt.rect(0, 0, 0, 0)

    function takeFrom() {
        const f = drawer.editor ? drawer.editor.drawerFrom : Qt.rect(0, 0, 0, 0)
        if (f.width <= 0 || !drawer.parent)
            return false
        drawer.fromAbs = f
        drawer.editor.drawerFrom = Qt.rect(0, 0, 0, 0)
        return true
    }

    function open() {
        if (!drawer.takeFrom() && !morph.opened)
            drawer.fromAbs = Qt.rect(drawer.x + (drawer.width - 140) / 2, drawer.y, 140, 32)
        drawer.closing = false
        drawer.selected = drawer.liveSelected
        drawer.alive = true
        morph.open()
    }

    Connections {
        target: drawer.editor
        ignoreUnknownSignals: true
        function onDrawerFromChanged() {
            if (drawer.alive && !drawer.closing && morph.opened)
                drawer.takeFrom()
        }
    }

    function close() {
        drawer.closing = true
        morph.close()
    }

    MouseArea {
        anchors.fill: parent
    }

    MorphCard {
        id: morph
        anchors.fill: parent
        srcWidth: drawer.fromAbs.width
        srcHeight: drawer.fromAbs.height
        srcRadius: Math.min(28, drawer.fromAbs.height / 2)
        srcX: drawer.fromAbs.x - drawer.x
        srcY: drawer.fromAbs.y - drawer.y
        contentHeight: drawer.height
        animateHeight: false
        cardRadius: 24
        cardColor: Colors.surfaceContainer
        cardBorderWidth: drawer.hiding ? 2 : 0
        cardBorderColor: Colors.primary
        onCloseFinished: drawer.alive = false

        Loader {
            id: contentLoader
            active: drawer.alive
            sourceComponent: Component {
                Item {
                    id: body
                    width: drawer.width
                    height: drawer.height

                    readonly property real contentHeight: flick.contentHeight

                    Flickable {
                        id: flick
                        anchors.fill: parent
                        contentWidth: flick.width
                        contentHeight: drawerCol.implicitHeight + 36
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: flick.contentHeight > flick.height

                        ColumnLayout {
                            id: drawerCol
                            x: 18
                            y: 18
                            width: flick.width - 36
                            spacing: 0

                            EditPager {
                                id: pager
                                Layout.fillWidth: true
                                host: drawer
                                page: drawer.sidePage

                                EditPage {
                                    name: ""
                                    spacing: 14

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: !drawer.itemPage
                                        spacing: 12

                                        EditPill {
                                            box: 36
                                            icon: "arrow_back"
                                            tip: drawer.returnItem !== "" ? "Back to " + (BarLayout.entry(drawer.returnItem)?.label ?? "the item") : "Back · Esc"
                                            onClicked: {
                                                if (drawer.returnItem !== "")
                                                    drawer.backToItem()
                                                else if (drawer.editor)
                                                    drawer.editor.drawerMode = ""
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.maximumWidth: 100000
                                            spacing: 0
                                            CustomText {
                                                content: drawer.tab === "general" ? "All edges"
                                                    : drawer.edgeSide.charAt(0).toUpperCase() + drawer.edgeSide.slice(1) + " edge"
                                                size: 17
                                                weight: 600
                                            }
                                            CustomText {
                                                content: drawer.tab === "general" ? "Border, shadow, panels and pinned apps"
                                                    : drawer.edgeBlocks.length === 0 ? "Nothing here yet · drag an item onto this edge"
                                                    : drawer.edgeBlocks.length === 1 ? "1 block" : drawer.edgeBlocks.length + " blocks"
                                                size: 12
                                                weight: 400
                                                customColor: Colors.surfaceVariantText
                                            }
                                        }
                                        M3IconButton {
                                            visible: drawer.returnItem !== ""
                                            icon: "close"
                                            tip: "Close · Esc"
                                            onClicked: if (drawer.editor) drawer.editor.drawerMode = ""
                                        }
                                    }

                                    BarEditDrawerItem {
                                        host: drawer
                                    }

                                    BarEditDrawerEdge {
                                        host: drawer
                                    }

                                    BarEditDrawerGeneral {
                                        host: drawer
                                    }
                                }

                                BarEditDrawerLook {
                                    host: drawer
                                }

                                EditPage {
                                    name: "itemshape"
                                    depth: 2
                                    back: "look"
                                    title: "Shape"

                                    ShapePicker {
                                        Layout.fillWidth: true
                                        columns: 5
                                        centered: true
                                        autoLabel: "None"
                                        autoIcon: "crop_square"
                                        autoHint: "Rounded rectangle"
                                        pickedHint: ""
                                        selected: drawer.itemShape === "none" ? "" : drawer.itemShape
                                        onPicked: name => BarLayout.setItemStyle(drawer.selected, "shape", name === "" ? "none" : name)
                                    }
                                }

                                EditPage {
                                    id: spacePage
                                    readonly property string selEdge: BarLayout.blockOfItem(drawer.selected)?.edge ?? "top"
                                    readonly property bool upright: spacePage.selEdge === "left" || spacePage.selEdge === "right"
                                    name: "space"
                                    title: "Space around it"
                                    canReset: drawer.selMargin[0] > 0 || drawer.selMargin[1] > 0
                                    onReset: BarLayout.clearMargins(drawer.selected)

                                    Repeater {
                                        model: [{ side: "left", label: spacePage.upright ? "Above" : "Left", icon: spacePage.upright ? "vertical_align_top" : "align_horizontal_left", i: 0 },
                                                { side: "right", label: spacePage.upright ? "Below" : "Right", icon: spacePage.upright ? "vertical_align_bottom" : "align_horizontal_right", i: 1 }]

                                        EditListRow {
                                            id: marginRow
                                            required property var modelData
                                            icon: marginRow.modelData.icon
                                            label: marginRow.modelData.label

                                            EditStepper {
                                                boxWidth: 116
                                                boxColor: Colors.surfaceContainerHighest
                                                value: drawer.selMargin[marginRow.modelData.i]
                                                from: 0
                                                to: 40
                                                stepSize: 2
                                                onPicked: v => BarLayout.setMargin(drawer.selected, marginRow.modelData.side, v)
                                            }
                                        }
                                    }
                                }

                                EditPage {
                                    name: "section"
                                    title: drawer.sectionSpec ? String(drawer.sectionSpec.label ?? "") : ""

                                    EditSpecList {
                                        instanceId: drawer.selected
                                        specs: drawer.selEntry && drawer.selEntry.options ? drawer.selEntry.options : []
                                        section: drawer.sectionSpec ? drawer.sectionSpec.key : "-"
                                        getter: function(key) { return drawer.optValue(key) }
                                        setter: function(key, v) { drawer.setOptValue(key, v) }
                                        onOpenSpec: spec => drawer.openPage("spec", spec)
                                    }
                                }

                                EditPage {
                                    name: "spec"
                                    depth: drawer.specBack === "" ? 1 : 2
                                    back: drawer.specBack
                                    title: drawer.sideSpec ? String(drawer.sideSpec.label ?? "") : ""

                                    ShapePicker {
                                        Layout.fillWidth: true
                                        visible: !!drawer.sideSpec && drawer.sideSpec.type === "shape"
                                        columns: 5
                                        centered: true
                                        showAuto: false
                                        selected: drawer.sideSpec && drawer.sideSpec.type === "shape" ? String(drawer.optValue(drawer.sideSpec.key) ?? "") : ""
                                        onPicked: name => drawer.setOptValue(drawer.sideSpec.key, name)
                                    }

                                    EditOptionRow {
                                        Layout.fillWidth: true
                                        visible: !!drawer.sideSpec && drawer.sideSpec.type === "buttons"
                                        spec: drawer.sideSpec && drawer.sideSpec.type === "buttons" ? drawer.sideSpec : ({})
                                        getter: function(key) { return drawer.optValue(key) }
                                        setter: function(key, v) { drawer.setOptValue(key, v) }
                                        listGetter: function(key) { return drawer.optList(key) }
                                        listAdd: function(key, v) { drawer.optListAdd(key, v) }
                                        listRemove: function(key, v) { drawer.optListRemove(key, v) }
                                    }
                                }

                                BarEditDrawerGroup {
                                    host: drawer
                                }

                                BarEditDrawerFine {
                                    host: drawer
                                }

                                BarEditDrawerBorder {
                                    host: drawer
                                }

                                BarEditDrawerShadow {
                                    host: drawer
                                }

                                BarEditDrawerPins {
                                    host: drawer
                                }
                            }
                        }
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 24
                        color: "transparent"

                        ScrollFade {
                            anchors.fill: parent
                            flickable: flick
                            size: 28
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.fill: parent
                        radius: 24
                        color: Colors.surfaceContainer
                        opacity: drawer.dragOut ? 0.94 : 0
                        visible: opacity > 0.01
                        Behavior on opacity {
                            EffectsAnim { speed: "default" }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 12

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: drawer.hiding ? 70 : 64
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: drawer.hiding ? Colors.primary : Colors.surfaceContainerHighest
                                Behavior on Layout.preferredWidth {
                                    SpatialAnim { speed: "fast" }
                                }
                                Behavior on color {
                                    EffectsColorAnim { speed: "default" }
                                }

                                MaterialIconSymbol {
                                    anchors.centerIn: parent
                                    content: drawer.editor && drawer.editor.mode === "app" ? "keep_off" : "delete"
                                    iconSize: drawer.hiding ? 31 : 28
                                    Behavior on iconSize { SpatialAnim { speed: "fast" } }
                                    customColor: drawer.hiding ? Colors.primaryText : Colors.surfaceText
                                }
                            }

                            CustomText {
                                Layout.alignment: Qt.AlignHCenter
                                content: !drawer.editor ? ""
                                    : (drawer.hiding ? "Release to " : "Drop here to ")
                                      + (drawer.editor.mode === "app" ? "unpin " : "hide ")
                                      + drawer.editor.label
                                size: 14
                                weight: 600
                                customColor: drawer.hiding ? Colors.primary : Colors.surfaceText
                            }
                        }
                    }
                }
            }
        }
    }
}
