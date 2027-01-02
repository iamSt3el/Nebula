import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import Qt5Compat.GraphicalEffects as GE
import QtQuick.Shapes
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Clipboard
import qs.modules.components.WallpaperSelector
import qs.modules.components.Osd
import qs.modules.components.AppLauncher
import qs.modules.components.CustomContextMenu
import "BarOps.js" as BarOps

Item {
    id: barBlock

    required property string blockId
    required property int index
    required property bool leaving
    property QtObject editor: null
    property real maxWidth: -1
    property real absX: 0
    property var coverTabs: []
    readonly property var layoutRef: layout

    function coveredAt(x0, w) {
        if (GlobalStates.barEditMode || !barBlock.isPill)
            return false
        const l = barBlock.absX + x0
        const r = l + w
        for (const t of barBlock.coverTabs) {
            if (t.id === barBlock.blockId)
                continue
            if (t.r > l + 1 && t.l < r - 1)
                return true
        }
        return false
    }
    property real spanL: 0
    property real spanR: 0
    property real spanF: 0
    property string edge: "top"
    property Item frame: null
    readonly property var edgeCfg: BarLayout.edge(barBlock.edge)
    readonly property bool far: barBlock.frame ? barBlock.frame.far : BarOps.isFarSide(barBlock.edge)
    readonly property bool vertical: barBlock.frame ? barBlock.frame.vertical : false
    readonly property bool sideCrowded: barBlock.vertical && !!barBlock.frame && !!barBlock.frame.compactIds && barBlock.frame.compactIds[barBlock.blockId] === true
    property var fullW: ({})

    function noteFull(id, w) {
        if (w <= 0 || Math.abs((barBlock.fullW[id] ?? -1) - w) < 0.5)
            return
        const n = Object.assign({}, barBlock.fullW)
        n[id] = w
        barBlock.fullW = n
    }

    function compactFor(id) {
        return barBlock.sideCrowded && (barBlock.fullW[id] ?? Infinity) > barBlock.barH - 4
    }
    readonly property real frameW: barBlock.frame ? barBlock.frame.width : layout.width
    readonly property real frameH: barBlock.frame ? barBlock.frame.height : layout.height
    readonly property real iconSize: barBlock.edgeCfg.iconSize
    readonly property real appIconSize: barBlock.iconSize > 0 ? barBlock.iconSize : Math.max(16, barBlock.barH - 16)

    function flipAbout(w, h) {
        return Qt.matrix4x4(0, 1, 0, (w - h) / 2, 1, 0, 0, (h - w) / 2, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    function mirrorAbout(w, h) {
        return barBlock.frame && barBlock.frame.side === "right"
            ? Qt.matrix4x4(1, 0, 0, 0, 0, -1, 0, h, 0, 0, 1, 0, 0, 0, 0, 1)
            : Qt.matrix4x4(-1, 0, 0, w, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    signal gone()

    property var lastInfo: null
    readonly property var liveInfo: BarLayout.blockById(barBlock.blockId)
    onLiveInfoChanged: if (barBlock.liveInfo) barBlock.lastInfo = barBlock.liveInfo
    readonly property var info: barBlock.liveInfo ?? barBlock.lastInfo
    readonly property var itemIds: barBlock.info ? barBlock.info.items : []
    readonly property string anchorSide: barBlock.info ? barBlock.info.anchor : "left"

    readonly property bool editMode: GlobalStates.barEditMode && layout.isPrimary
    readonly property bool editing: barBlock.editMode && !barBlock.leaving
    readonly property bool blockSelected: !!barBlock.editor && barBlock.editor.selectedBlock === barBlock.blockId
    readonly property bool otherBlockSelected: barBlock.editing && !!barBlock.editor && barBlock.editor.selectedBlock !== ""
        && !barBlock.blockSelected
    // this block's slice of the edit-mode sweep, from its own place on the screen
    readonly property real revealT: GlobalStates.barRevealAt(barBlock.absX + barBlock.width / 2,
                                                             barBlock.frameW)
    readonly property bool handlesIn: barBlock.revealT > 0.55
    readonly property string shape: BarLayout.blockShape(barBlock.blockId, barBlock.edge)
    readonly property bool isPill: barBlock.shape === "pill"
    readonly property string tintRole: BarLayout.blockStyle(barBlock.blockId, "tint", "none")
    readonly property bool tintShown: barBlock.tintRole !== "none" && !barBlock.isPill && barBlock.itemIds.length > 0
    readonly property bool split: barBlock.isPill && BarLayout.splitBlock(barBlock.blockId)
    property real clearT: barBlock.split ? 1 : 0
    Behavior on clearT { EffectsAnim { speed: "default" } }
    readonly property color plateFill: barBlock.tintRole === "none" ? Colors.surface
        : Qt.tint(Colors.surface, Qt.alpha(BarLayout.roleColor(barBlock.tintRole), 0.22))
    property real pillTintT: barBlock.isPill && barBlock.tintRole !== "none" && !barBlock.split ? 1 : 0
    Behavior on pillTintT { EffectsAnim { speed: "default" } }
    property color pillTintColor: BarLayout.roleColor(barBlock.tintRole === "none" ? "primary" : barBlock.tintRole)
    Behavior on pillTintColor { enabled: !Colors.shifting; EffectsColorAnim {} }
    readonly property real pillOpacity: Math.max(0, Math.min(100, BarLayout.blockStyle(barBlock.blockId, "opacity", 100))) / 100
    property real fadeK: barBlock.isPill && !barBlock.split ? 1 - barBlock.pillOpacity : 0
    Behavior on fadeK { EffectsAnim { speed: "default" } }
    readonly property real pillClear: Math.max(barBlock.clearT, barBlock.fadeK)
    readonly property real pillTintRgb: Math.round(barBlock.pillTintColor.r * 255) * 65536
        + Math.round(barBlock.pillTintColor.g * 255) * 256 + Math.round(barBlock.pillTintColor.b * 255)
    property real pillT: barBlock.isPill ? 1 : 0
    property real flatT: barBlock.shape === "flat" ? 1 : 0
    Behavior on pillT { enabled: BarLayout.settled; SpatialAnim { speed: "default" } }
    Behavior on flatT { enabled: BarLayout.settled; SpatialAnim { speed: "default" } }
    readonly property var gaps: BarLayout.gapModel ? BarLayout.blockGaps(barBlock.blockId, barBlock.edge) : null
    readonly property real gapBefore: barBlock.gaps ? barBlock.gaps.gapBefore : -1
    readonly property real offset: barBlock.gaps ? barBlock.gaps.offset : 0
    property real drop: barBlock.gaps ? Math.max(0, barBlock.gaps.edge)
        : (barBlock.frame ? barBlock.frame.pillMargin : 0) * barBlock.pillT
    Behavior on drop { enabled: BarLayout.settled && barBlock.gaps !== null && !BarLayout.gapDragging; SpatialAnim { speed: "default" } }
    readonly property real lean: barBlock.gaps ? Math.tan((barBlock.gaps.slant ?? 0) * Math.PI / 180) : 0
    function leanMatrix(h) {
        return Qt.matrix4x4(1, -barBlock.lean, 0, barBlock.lean * h / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }
    property real pillRadius: {
        const r = barBlock.gaps ? barBlock.gaps.radius : BarLayout.blockStyle(barBlock.blockId, "radius", -1)
        return r < 0 ? barBlock.barH / 2 : Math.min(r, barBlock.barH / 2)
    }
    Behavior on pillRadius { enabled: BarLayout.settled && barBlock.gaps !== null && !BarLayout.gapDragging; SpatialAnim { speed: "default" } }
    readonly property var screenCorners: {
        const c = BarLayout.blockCorners(barBlock.blockId)
        const f = k => c[k] === null ? barBlock.pillRadius : Math.min(c[k], barBlock.barH / 2)
        return { tl: f("tl"), tr: f("tr"), br: f("br"), bl: f("bl"),
                 custom: c.tl !== null || c.tr !== null || c.br !== null || c.bl !== null }
    }
    readonly property var frameCorners: {
        const c = barBlock.screenCorners
        if (!c.custom)
            return null
        switch (barBlock.edge) {
        case "bottom": return { nl: c.bl, nr: c.br, fl: c.tl, fr: c.tr }
        case "left":   return { nl: c.tl, nr: c.bl, fl: c.tr, fr: c.br }
        case "right":  return { nl: c.tr, nr: c.br, fl: c.tl, fr: c.bl }
        }
        return { nl: c.tl, nr: c.tr, fl: c.bl, fr: c.br }
    }
    readonly property var geomSig: [barBlock.x, barBlock.y, barBlock.width, barBlock.visible, barBlock.pc, barBlock.pillRadius, barBlock.frameCorners,
        barBlock.pillT, barBlock.flatT, barBlock.drop, barBlock.tabOpen, barBlock.fixedWidth,
        barBlock.wantedBase, barBlock.leaving, barBlock.shape, barBlock.floating, barBlock.merged, barBlock.sealed, barBlock.anchorSide,
        barBlock.clearT, barBlock.fadeK, barBlock.pillTintT, barBlock.pillTintRgb, barBlock.lineUp, barBlock.panelCorner,
        barBlock.bodyX, barBlock.bodyW, barBlock.bodyH]
    onGeomSigChanged: if (barBlock.frame && barBlock.frame.markGeom) barBlock.frame.markGeom()
    readonly property var tabSig: [barBlock.tabX, barBlock.tabW, barBlock.tabH, barBlock.floatGap, barBlock.goo,
        barBlock.gooX, barBlock.gooW, barBlock.gooH, barBlock.srcX, barBlock.srcW, barBlock.gooHost, barBlock.sealL, barBlock.sealR]
    onTabSigChanged: {
        if (!barBlock.frame || barBlock.morphLive)
            return
        if (barBlock.growLive && barBlock.Window.window) {
            barBlock.growDirty = true
            return
        }
        if (barBlock.frame.markTabs)
            barBlock.frame.markTabs()
    }
    readonly property bool centred: BarLayout.opensCentred(barBlock.shownKind !== "" ? barBlock.shownKind : barBlock.lastKind)
    readonly property string panelStyle: barBlock.panelStyleOf(barBlock.shownKind !== "" ? barBlock.shownKind : barBlock.lastKind)
    function panelStyleOf(k) {
        return BarLayout.opensCentred(k) ? "floating" : BarLayout.panelStyleFor(barBlock.blockId, barBlock.edge, barBlock.shape)
    }
    readonly property real contentNearL: barBlock.floating ? barBlock.panelCorner
        : barBlock.merged && barBlock.tabX < -0.5 ? barBlock.panelCorner : 0
    readonly property real contentNearR: barBlock.floating ? barBlock.panelCorner
        : barBlock.merged && barBlock.tabX + barBlock.tabW > barBlock.width + 0.5 ? barBlock.panelCorner : 0
    function contentCorner(corner, farR) {
        const top = corner[0] === "t"
        const left = corner[1] === "l"
        if (!barBlock.vertical)
            return (barBlock.far ? !top : top) ? (left ? barBlock.contentNearL : barBlock.contentNearR) : barBlock.contentFar(farR)
        return (barBlock.far ? !left : left) ? (top ? barBlock.contentNearL : barBlock.contentNearR) : barBlock.contentFar(farR)
    }
    function contentFar(attachedR) {
        if (barBlock.merged || barBlock.floating)
            return barBlock.panelCorner
        if (barBlock.isPill)
            return attachedR
        return barBlock.acrossOf(barBlock.lastKind) >= barBlock.panelRoom - 1 ? 0 : barBlock.panelCorner
    }
    readonly property bool floating: barBlock.panelStyle === "floating"
    readonly property bool fusedAttach: barBlock.panelStyle === "attached" && barBlock.isPill && !!barBlock.frame
        && !!barBlock.frame.fused && (barBlock.frame.fused[barBlock.blockId]?.ids.length ?? 1) > 1
    readonly property bool sealed: barBlock.crowded && barBlock.sealable && barBlock.isPill
    readonly property bool merged: !barBlock.sealed && (barBlock.crowded || barBlock.fusedAttach)
    property bool crowded: false
    property bool sealable: false
    property bool sealWait: false
    property int sealLead: 0
    readonly property var sealGoal: barBlock.sealed && barBlock.frame && barBlock.frame.sealSpan && barBlock.heldW > 0.5
        ? barBlock.frame.sealSpan(barBlock, barBlock.heldX, barBlock.heldW) : ({ l: 0, r: 0 })
    property real sealL: barBlock.sealGoal.l
    property real sealR: barBlock.sealGoal.r
    Behavior on sealL {
        NumberAnimation {
            duration: M3Motion.scaled(barBlock.sealed ? 190 : 170)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.morph.curve
        }
    }
    Behavior on sealR {
        NumberAnimation {
            duration: M3Motion.scaled(barBlock.sealed ? 190 : 170)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.morph.curve
        }
    }
    Timer {
        id: sealTimer
        interval: Math.max(1, barBlock.sealLead)
        onTriggered: barBlock.sealWait = false
    }
    function sealCentre(w) {
        return w > barBlock.width ? barBlock.width / 2 : barBlock.srcX + barBlock.srcW / 2
    }
    function judgeSeal(w) {
        barBlock.sealable = !!barBlock.frame && !!barBlock.frame.canSeal
            && barBlock.frame.canSeal(barBlock, barBlock.alignX(w, barBlock.sealCentre(w)), w)
    }
    function readySeal(k) {
        if (!barBlock.isPill || barBlock.panelStyleOf(k) !== "attached" || !barBlock.frame || !barBlock.frame.crowds)
            return
        if (barBlock.vertical)
            barBlock.preload(k)
        const w = barBlock.alongOf(k)
        barBlock.crowded = barBlock.frame.crowds(barBlock, w)
        if (barBlock.crowded)
            barBlock.judgeSeal(w)
    }
    function leadSeal() {
        const goal = barBlock.frame.sealSpan(barBlock, barBlock.revealX, barBlock.revealW)
        const open = barBlock.frame.sealOpen(barBlock, goal)
        return open < 0.05 ? 0 : M3Motion.scaled((barBlock.animKind === "osd" ? 60 : 130) * open)
    }
    function updateCrowded() {
        if (barBlock.shownKind !== "") {
            if (!barBlock.crowded)
                barBlock.crowded = barBlock.panelStyle === "attached" && !!barBlock.frame && !!barBlock.frame.crowds
                    && barBlock.frame.crowds(barBlock)
            if (barBlock.crowded)
                barBlock.judgeSeal(barBlock.tabNaturalW)
        } else if (!barBlock.tabOpen) {
            barBlock.crowded = false
        }
    }
    onTabOpenChanged: barBlock.updateCrowded()
    onTabNaturalWChanged: barBlock.updateCrowded()
    readonly property real panelGapSetting: BarLayout.blockPanelGap(barBlock.blockId)
    readonly property bool fusedHostNow: barBlock.merged && !!barBlock.frame && !!barBlock.frame.fusedCovers
        && barBlock.frame.fusedCovers(barBlock, barBlock.tabTargetX, barBlock.tabNaturalW)
    property bool fusedHeld: false
    onFusedHostNowChanged: if (barBlock.shownKind !== "") barBlock.fusedHeld = barBlock.fusedHostNow
    readonly property bool fusedHost: barBlock.shownKind !== "" ? barBlock.fusedHostNow : barBlock.fusedHeld
    readonly property real centreGap: Math.max(barBlock.panelGapSetting, (barBlock.frameH
        - barBlock.acrossOf(barBlock.shownKind !== "" ? barBlock.shownKind : barBlock.lastKind)) / 2
        - (barBlock.frame && barBlock.frame.blockTop ? barBlock.frame.blockTop(barBlock) : 0) - barBlock.barH)
    property bool gapGlide: false
    property real floatGap: barBlock.floatGapTarget
    Behavior on floatGap {
        enabled: barBlock.gapGlide
        NumberAnimation {
            duration: barBlock.spanDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: barBlock.spanCurve
            onRunningChanged: if (!running) barBlock.gapGlide = false
        }
    }
    readonly property real floatGapTarget: barBlock.centred ? barBlock.centreGap
        : barBlock.floating ? barBlock.panelGapSetting
        : barBlock.fusedHost ? 0
        : barBlock.merged ? Math.max(barBlock.panelGapSetting, 8) * Math.max(0, Math.min(1, (barBlock.tabH - barBlock.barH) / 24)) : 0
    readonly property bool sharedMotion: (SettingsConfig.general.panelMorph ?? "default") === "shared"
    readonly property bool morphFloat: barBlock.sharedMotion && barBlock.floating && !barBlock.quickMotion
    readonly property bool morphRide: barBlock.morphFloat && barBlock.gooFrom === null
    readonly property real rideDx: barBlock.morphRide && !barBlock.pouring && barBlock.goo < 0.999
        ? Math.round((1 - barBlock.morphPose.far) * (barBlock.srcX + barBlock.srcW / 2 - barBlock.gooX - barBlock.gooW / 2)) : 0
    function bezAt(x1, y1, x2, y2, x) {
        if (x <= 0)
            return 0
        if (x >= 1)
            return 1
        let lo = 0, hi = 1, t = x
        for (let i = 0; i < 18; i++) {
            const bx = 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t
            if (bx < x)
                lo = t
            else
                hi = t
            t = (lo + hi) / 2
        }
        return 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t
    }
    function emph(x) {
        const c = M3Motion.morph.curve
        return barBlock.bezAt(c[0], c[1], c[2], c[3], x)
    }
    property real goo: { barBlock.snapKick; return barBlock.floating && barBlock.shownKind !== "" ? 1 : 0 }
    Behavior on goo {
        enabled: barBlock.floating && !barBlock.gooSnap
        NumberAnimation {
            id: gooAnim
            duration: barBlock.morphFloat ? (barBlock.shownKind !== "" ? M3Motion.morph.openDuration : M3Motion.morph.closeDuration)
                : M3Motion.scaled(barBlock.quickMotion ? (barBlock.shownKind !== "" ? 380 : 260)
                : barBlock.shownKind !== "" ? 520 : 400)
            easing.type: barBlock.morphFloat ? Easing.Linear
                : barBlock.quickMotion && barBlock.shownKind === "" ? Easing.OutCubic : Easing.InOutCubic
            onRunningChanged: if (!running && barBlock.morphFloat && barBlock.shownKind !== "" && !barBlock.closing) barBlock.checkSettled()
        }
    }
    property var morphRun: ({ rise: false, g: 0, near: 0, far: 0, text: 0 })
    readonly property var morphPose: {
        const r = barBlock.morphRun
        const g = barBlock.goo
        const unit = x => Math.max(0, Math.min(1, x))
        if (r.rise) {
            const u = r.g > 0.999 ? 1 : unit((g - r.g) / (1 - r.g))
            const up = (from, t) => from + (1 - from) * t
            return {
                near: up(r.near, barBlock.bezAt(0.3, 0, 0.1, 1, (u - 0.104) / 0.896)),
                far: up(r.far, barBlock.emph(u)),
                text: up(r.text, barBlock.bezAt(0.3, 0, 0.1, 1, (u - 0.37) / 0.34))
            }
        }
        const u = r.g < 0.001 ? 1 : unit((r.g - g) / r.g)
        return {
            near: r.near * (1 - barBlock.emph(u / 0.8)),
            far: r.far * (1 - barBlock.bezAt(0.3, 0, 0.1, 1, u)),
            text: r.text * (1 - unit(u / 0.15))
        }
    }
    readonly property bool morphLive: barBlock.morphFloat && gooAnim.running
    function aimMorph() {
        const rise = barBlock.shownKind !== ""
        if (rise === barBlock.morphRun.rise)
            return
        const now = barBlock.morphPose
        barBlock.morphRun = { rise: rise, g: barBlock.goo, near: barBlock.gooFrom ? now.far : now.near, far: now.far,
                              text: Math.max(0, Math.min(1, barBlock.contentT)) }
    }
    property real gooX: 0
    property real gooW: 0
    property real gooH: 0
    function trackGoo() {
        if (barBlock.shownKind === "")
            return
        barBlock.gooX = barBlock.tabX
        barBlock.gooW = barBlock.tabW
        barBlock.gooH = Math.max(0, barBlock.tabH - barBlock.barH)
    }
    property int openSeq: 0
    property var gooFrom: null
    property real handoffShutAt: 0

    function gooRectOf(r) {
        const m = barBlock.mapFromItem(null, r.x, r.y, r.width, r.height)
        return { x: m.x, w: m.width, h: m.height, y: barBlock.far ? barBlock.barH - m.y - m.height : m.y }
    }

    function handOff(kind, heroes) {
        BarLayout.handOff(kind, panelClip.mapToItem(null, 0, 0, panelClip.width, panelClip.height), heroes, barBlock)
    }

    function takeHandoff(kind) {
        const h = BarLayout.panelHandoff
        if (!h || h.kind !== kind || h.block === barBlock || Date.now() - h.at > 600)
            return
        const f = barBlock.frame
        if (!f || !f.visible || !f.present || !f.visibleBlocks || f.visibleBlocks.indexOf(barBlock) < 0)
            return
        BarLayout.panelHandoff = null
        if (h.free) {
            if (barBlock.sharedMotion)
                heroes.passed = (h.heroes ?? []).map(x => Object.assign({ free: true }, x))
            return
        }
        if (!barBlock.sharedMotion || !barBlock.floating)
            return
        barBlock.gooFrom = barBlock.gooRectOf(h.rect)
        heroes.passed = h.heroes ?? []
        heroes.passedRect = h.rect
        if (h.block)
            h.block.shutForHandoff()
    }

    function shutForHandoff() {
        barBlock.handoffShutAt = Date.now()
        if (barBlock.panelKind === "")
            barBlock.handoffSnap()
    }

    function handoffSnap() {
        barBlock.handoffShutAt = 0
        heroes.reset()
        barBlock.snapShut()
    }

    readonly property string heroKind: heroes.kind

    onShownKindChanged: {
        barBlock.aimMorph()
        barBlock.aimPour()
        heroes.shownChanged(barBlock.panelSwap)
        if (barBlock.shownKind === "")
            barBlock.gooFrom = null
        if (barBlock.shownKind !== "") {
            barBlock.heldX = barBlock.tabTargetX
            barBlock.heldW = barBlock.tabTargetW
            barBlock.fusedHeld = barBlock.fusedHostNow
        }
        barBlock.updateCrowded()
        if (barBlock.shownKind !== "" && layout.nextPanelSeq)
            barBlock.openSeq = layout.nextPanelSeq()
        barBlock.trackGoo()
        barBlock.queueSync()
    }
    onTabXChanged: barBlock.trackGoo()
    onTabWChanged: barBlock.trackGoo()
    onTabHChanged: barBlock.trackGoo()
    property real plateX: 0
    property real plateW: 0
    property real plateH: 0
    property real plateR: 0
    property Item pourMeter: null
    readonly property var pourMeters: {
        barBlock.slotRev
        const out = []
        if (!barBlock.split || !barBlock.morphFloat)
            return out
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            const m = s && s.loaderItem ? s.loaderItem.pourMeter ?? null : null
            if (m)
                out.push(m)
        }
        return out
    }
    readonly property Item pourLayer: pourLoader.item
    readonly property bool pouring: !!barBlock.pourLayer && barBlock.pourLayer.live
    readonly property var pourPose: barBlock.pourLayer ? barBlock.pourLayer.pose : null
    readonly property Item pourHost: barBlock.pouring ? barBlock.pourLayer.meter : null
    onPouringChanged: if (barBlock.frame && barBlock.frame.syncTabs) barBlock.frame.syncTabs()

    function aimPour() {
        const layer = barBlock.pourLayer
        if (!layer)
            return
        if (barBlock.panelSwap)
            layer.drop()
        else
            layer.go(barBlock.shownKind !== "")
    }

    Loader {
        id: pourLoader
        parent: barBlock.frame && barBlock.frame.underlay ? barBlock.frame.underlay : barBlock
        active: barBlock.pourMeters.length > 0
        source: "BarPour.qml"
        onLoaded: {
            pourLoader.item.block = barBlock
            pourLoader.item.meters = Qt.binding(() => barBlock.pourMeters)
        }
    }

    function plateFrom(item) {
        barBlock.plateW = 0
        barBlock.pourMeter = null
        if (!item || !barBlock.split)
            return
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (!s || s.leaving || s.loaderItem !== item)
                continue
            const h = BarLayout.plateH(s.itemId, barBlock.barH)
            const shaped = (item.plateShape ?? "") !== ""
                || BarLayout.plateShape(s.itemId, s.contentWidth, s.contentHeight) !== ""
            const ih = shaped ? h * 0.78 : h - 2
            const w = shaped ? ih : BarLayout.plateW(s.itemId, s.contentWidth, s.contentHeight, barBlock.barH) - 2
            const c = s.mapToItem(barBlock, s.margin[0] + s.innerWidth / 2, 0).x
            barBlock.plateX = c - w / 2
            barBlock.plateH = ih
            barBlock.plateR = shaped ? ih / 2 : Math.max(0, BarLayout.plateRadius(s.itemId, h) - 1)
            barBlock.plateW = w
            barBlock.pourMeter = item.pourMeter ?? null
            return
        }
    }
    readonly property var gooHost: barBlock.split && barBlock.plateW > 0
        ? { x: barBlock.plateX, w: barBlock.plateW, y: (barBlock.barH - barBlock.plateH) / 2,
            h: barBlock.plateH, r: barBlock.plateR }
        : { x: 0, w: barBlock.width, y: 0, h: barBlock.barH, r: barBlock.pillRadius }
    readonly property real contentT: barBlock.growLive || growInAnim.running ? barBlock.growText
        : !barBlock.floating ? 1
        : barBlock.pouring ? barBlock.pourPose.text
        : barBlock.morphRide ? barBlock.morphPose.text
        : barBlock.morphFloat ? barBlock.bezAt(0, 0, 0.6, 1, Math.max(0, Math.min(1, (barBlock.goo * 500 - 60) / 200)))
        : barBlock.quickMotion ? Math.max(0, Math.min(1, (barBlock.goo - 0.55) / 0.35))
        : Math.max(0, Math.min(1, (barBlock.goo - 0.75) / 0.25))
    readonly property var gooShape: {
        if (barBlock.pouring)
            return Object.assign({}, barBlock.pourLayer.frame, { k: 0 })
        if (barBlock.morphFloat) {
            const f = barBlock.gooFrom
            const p = barBlock.morphPose.far
            const q = f ? p : barBlock.morphPose.near
            const x0 = f ? f.x : barBlock.srcX, w0 = f ? f.w : Math.max(2, barBlock.srcW)
            const y0 = f ? f.y : 0, h0 = f ? f.h : barBlock.barH
            const fx = barBlock.gooX, fw = barBlock.gooW, fy = barBlock.barH + barBlock.floatGap, fh = barBlock.gooH
            const r0 = f ? barBlock.panelCorner : barBlock.gooHost.r
            const near = y0 + (fy - y0) * q
            const far = y0 + h0 + (fy + fh - y0 - h0) * p
            return {
                x: x0 + (fx - x0) * p,
                y: near,
                w: w0 + (fw - w0) * p,
                h: Math.max(2, far - near),
                r: r0 + (barBlock.panelCorner - r0) * p,
                k: f ? 0 : Math.min(18 * (1 - q), 0.7 * Math.max(0, near - y0))
            }
        }
        const g = barBlock.goo
        const s1 = Math.min(1, g / 0.45)
        const s2 = Math.max(0, (g - 0.45) / 0.55)
        const fw = barBlock.gooW
        const fh = barBlock.gooH
        const fx = barBlock.gooX
        const fy = barBlock.barH + barBlock.floatGap
        const host = barBlock.split && barBlock.plateW > 0
        const cx = barBlock.srcX + barBlock.srcW / 2
        const w0 = host ? Math.max(2, barBlock.plateW - 32) : Math.min(Math.max(barBlock.srcW, 24), 44)
        const h0 = host ? Math.max(2, barBlock.plateH - 32) : Math.max(8, barBlock.barH - 12)
        const x0 = host ? barBlock.plateX + (barBlock.plateW - w0) / 2 : cx - w0 / 2
        const y0 = (barBlock.barH - h0) / 2
        const mw = fw * 0.8
        const mh = fh * 0.76
        const mx = fx + (fw - mw) / 2
        const my = barBlock.barH + barBlock.floatGap * 0.5
        const early = g < 0.45
        return {
            x: early ? x0 + (mx - x0) * s1 : mx + (fx - mx) * s2,
            y: early ? y0 + (my - y0) * s1 : my + (fy - my) * s2,
            w: early ? w0 + (mw - w0) * s1 : mw + (fw - mw) * s2,
            h: early ? h0 + (mh - h0) * s1 : mh + (fh - mh) * s2,
            k: 16 * (1 - s2)
        }
    }
    onGooShapeChanged: if ((barBlock.morphLive || barBlock.pouring) && barBlock.frame && barBlock.frame.syncTabs) barBlock.frame.syncTabs()
    readonly property bool bumpHiding: !!barBlock.frame && barBlock.frame.bumpMode === true
    readonly property real hideT: !barBlock.bumpHiding ? 1
        : Math.max(0, Math.min(1, barBlock.isPill ? barBlock.frame.reveal : barBlock.frame.bumpDepth))
    readonly property real hideLift: !barBlock.bumpHiding ? 0 : barBlock.isPill ? barBlock.frame.slide
        : (1 - barBlock.frame.bumpDepth) * (barBlock.barH + barBlock.frame.edgeInset)
    readonly property real ghostLift: barBlock.ghostBlock
        ? barBlock.drop + barBlock.sink + barBlock.barH + (barBlock.frame ? barBlock.frame.edgeInset - barBlock.frame.borderNear : 0) : 0
    y: barBlock.far ? barBlock.edgeH - barBlock.barH - barBlock.drop - barBlock.sink + barBlock.hideLift + barBlock.ghostLift
                    : barBlock.drop + barBlock.sink - barBlock.hideLift - barBlock.ghostLift
    readonly property real edgeH: barBlock.edgeCfg.height
    readonly property real barH: {
        const v = BarLayout.blockStyle(barBlock.blockId, "height", -1)
        return barBlock.isPill && typeof v === "number" && v > 0 ? Math.max(20, Math.min(96, v)) : barBlock.edgeH
    }
    readonly property real sink: Math.max(-barBlock.drop, (barBlock.edgeH - barBlock.barH) / 2)
    property real lineUp: barBlock.frame && barBlock.frame.lineUpDepth ? barBlock.frame.lineUpDepth * barBlock.stepT : 0
    Behavior on lineUp { enabled: BarLayout.settled; SpatialAnim { speed: "default" } }
    readonly property real basePad: barBlock.anchorSide === "center" ? 15 : 10
    readonly property real stepT: (1 - barBlock.pillT) * (1 - barBlock.flatT)
    readonly property real roundT: barBlock.pillT + barBlock.stepT
    readonly property var corners: barBlock.frame && barBlock.frame.cornerOf
        ? barBlock.frame.cornerOf(barBlock.blockId, barBlock.frame.sdfField) : null
    readonly property real pad: barBlock.sidePad(false, barBlock.corners ? barBlock.corners.l : 0)
    readonly property real padR: barBlock.sidePad(true, barBlock.corners ? barBlock.corners.r : 0)

    function sidePad(fromRight, corner) {
        let last = barBlock.endPad(null, corner)
        let sum = 0
        let rest = 1
        for (const c of barBlock.edgeCells(fromRight)) {
            if (rest <= 0.001)
                break
            last = barBlock.endPad(fromRight ? c.cell.dot.edgeR : c.cell.dot.edgeL, corner)
            const k = rest * c.pc
            sum += k * last
            rest -= k
        }
        return sum + rest * last
    }

    function edgeCells(fromRight) {
        barBlock.slotRev
        const out = []
        const n = itemRow.repeater.count
        for (let j = 0; j < n; j++) {
            const s = itemRow.repeater.itemAt(fromRight ? n - 1 - j : j)
            if (!s || s.ghost || s.pc <= 0.001)
                continue
            const pc = Math.min(1, s.pc)
            const inner = (s.loaderItem ? s.loaderItem.edgeCells ?? [] : []).filter(m => !!m && m.pc > 0.001)
            if (fromRight)
                inner.reverse()
            for (const m of inner)
                out.push({ slot: s, cell: m, pc: pc * Math.min(1, m.pc) })
            if (!inner.length)
                out.push({ slot: s, cell: s, pc: pc })
        }
        return out
    }

    function endPad(edge, corner) {
        if (barBlock.split)
            return 0
        if (!edge)
            return barBlock.basePad
        const most = edge.exact ? Infinity : barBlock.basePad
        const fit = side => Math.max(0, Math.min(most, side - edge.off)) - barBlock.basePad
        const stepW = corner > 0.5 ? barBlock.stepT : 0
        return barBlock.basePad + fit(edge.gap) * barBlock.pillT
            + fit(Math.max(edge.gap, corner - edge.r)) * stepW
    }

    function edgeShape(slot, fromRight, cell) {
        const top = cell.loaderItem
        if (!top)
            return null
        const own = cell === slot
        const before = slot.contentStart - slot.inset
        const after = slot.fullW - before - slot.contentWidth
        const hug = cell.tinted || slot.tinted ? 0 : top.edgeHug ?? 0
        if (hug > 0)
            return { gap: Math.max(0, (barBlock.barH - hug) / 2), off: fromRight ? after : before, r: hug / 2, exact: true }
        const plate = top.edgePlate ?? 0
        if (plate > 0) {
            const off = fromRight ? after : before
            return plate >= barBlock.barH * 0.45 && off < barBlock.basePad
                ? { gap: (barBlock.barH - plate) / 2, off: off, r: plate / 2 } : null
        }
        const start = own ? slot.inset : slot.contentStart + cell.along
        let found = null
        let nearest = Infinity
        const walk = (it, depth) => {
            if (!it || !it.visible || depth > 12)
                return
            const w = it.restW ?? it.width
            const h = it.restH ?? it.height
            if (it.radius !== undefined && it.color !== undefined
                    && h >= barBlock.barH * 0.45 && w >= h * 0.6) {
                const left = it.mapToItem(slot, 0, 0).x - start + (it.width - w) / 2
                const off = fromRight ? cell.fullW - (left + w) + (own ? 0 : after) : left + (own ? 0 : before)
                if (off < nearest && off < barBlock.basePad) {
                    nearest = off
                    found = { gap: (barBlock.barH - h) / 2, off: off,
                              r: Math.min(it.radius, w / 2, h / 2) }
                }
            }
            for (const c of it.children)
                walk(c, depth + 1)
        }
        walk(top, 0)
        return found
    }

    function measureEdges() {
        if (typeof barBlock.edgeShape !== "function" || !barBlock.visible)
            return
        for (const fromRight of [false, true]) {
            for (const c of barBlock.edgeCells(fromRight)) {
                if (!c.slot.leaving && c.slot.itemShown && !c.cell.leaving && c.cell.itemShown)
                    c.cell.dot.noteEdge(fromRight, barBlock.edgeShape(c.slot, fromRight, c.cell))
                if (c.slot.wanted && c.cell.wanted && c.pc >= 0.999)
                    break
            }
        }
    }

    onSlotLayoutChanged: Qt.callLater(barBlock.measureEdges)
    onBarHChanged: Qt.callLater(barBlock.measureEdges)
    onShownCountChanged: Qt.callLater(barBlock.measureEdges)
    onPcChanged: Qt.callLater(barBlock.measureEdges)

    readonly property real gap: barBlock.split ? Math.max(6, barBlock.edgeCfg.itemGap) : barBlock.edgeCfg.itemGap

    property string clickedKind: ""
    property string hoverKind: ""
    property string lastKind: ""
    property string shownKind: ""
    property int curSlot: 0
    readonly property var slots: [slotA, slotB, slotC]
    readonly property Item curSlotItem: barBlock.slots[barBlock.curSlot]
    readonly property var familyKinds: ["launcher", "clipboard", "wallpaper"]
    readonly property bool familyShown: barBlock.familyKinds.indexOf(barBlock.shownKind) >= 0
    property string openerId: ""
    property string heroOpener: ""
    property string pendingKind: ""
    property Item pendingItem: null
    property bool pendingClicked: false
    property bool tabSnap: false
    property var itemLeaving: ({})
    property real srcX: 0
    property real srcW: 0

    readonly property bool hovering: blockHover.hovered || tabHover.hovered
    readonly property bool sysHost: barBlock.edge === BarLayout.sysEdge && layout.isPrimary && barBlock.blockId === BarLayout.sysHostId
    function hostsKind(k) {
        if (!layout.isPrimary || barBlock.leaving)
            return false
        if (BarLayout.panelItemHost(k))
            return barBlock.hasItem(k)
        return BarLayout.familyAway ? barBlock.blockId === BarLayout.familyLiveHost : barBlock.sysHost
    }
    function sysKindNow() {
        return GlobalStates.clipboardOpen && barBlock.hostsKind("clipboard") ? "clipboard"
            : GlobalStates.wallpaperOpen && barBlock.hostsKind("wallpaper") ? "wallpaper"
            : barBlock.sysHost && GlobalStates.osdOpen && BarLayout.osdHostItem === "" ? "osd" : ""
    }
    readonly property string sysKind: barBlock.sysKindNow()
    function isSys(k) {
        return k === "clipboard" || k === "wallpaper" || k === "osd"
    }
    readonly property bool launchHost: barBlock.hostsKind("launcher")
    function previewOpener(k) {
        return BarLayout.panelHostItem(k)
    }
    readonly property bool previewHost: layout.isPrimary && !barBlock.leaving && GlobalStates.panelPreview !== ""
        && (GlobalStates.panelPreview === "wallpaper" || GlobalStates.panelPreview === "clipboard" ? barBlock.hostsKind(GlobalStates.panelPreview)
            : barBlock.hasItem(barBlock.previewOpener(GlobalStates.panelPreview)))
    readonly property string panelKind: barBlock.launchHost && GlobalStates.launcherPreview ? "launcher"
        : barBlock.previewHost ? GlobalStates.panelPreview
        : barBlock.leaving ? ""
        : barBlock.editMode ? (!GlobalStates.barEditTest ? ""
            : barBlock.osdWant || barBlock.sysKindNow() === "osd" ? "osd" : "")
        : barBlock.sysKindNow() !== "" ? barBlock.sysKindNow()
        : barBlock.launchHost && GlobalStates.appLauncherOpen ? "launcher"
        : barBlock.clickedKind !== "" ? barBlock.clickedKind
        : barBlock.hovering && barBlock.hoverKind !== "" ? barBlock.hoverKind
        : barBlock.osdWant && barBlock.tuckHost === "" ? "osd" : ""

    readonly property bool osdHost: layout.isPrimary && BarLayout.osdHostItem !== ""
        && barBlock.hasItem(BarLayout.osdHostItem)
    readonly property bool osdWant: barBlock.osdHost && GlobalStates.osdOpen


    readonly property real openHeight: barBlock.frameH - (barBlock.isPill ? (barBlock.frame ? barBlock.frame.pillMargin : ServiceGaps.pillMargin) * 2 : 0)
    readonly property real panelRoom: barBlock.openHeight - barBlock.barH - (barBlock.floating || barBlock.merged ? barBlock.panelGapSetting : 0) - (barBlock.frame ? Math.max(barBlock.frame.panelFar, barBlock.frame.farReserve) + barBlock.frame.borderNear : 0)
    readonly property real heightRoom: barBlock.vertical ? barBlock.spanR - barBlock.spanL : barBlock.panelRoom
    readonly property real widthRoom: barBlock.vertical ? barBlock.panelRoom : barBlock.frameW - 32

    function alongOf(k) {
        return barBlock.vertical ? barBlock.contentHeight(k) : barBlock.kindWidth(k)
    }

    function acrossOf(k) {
        return barBlock.vertical ? barBlock.kindWidth(k) : barBlock.contentHeight(k)
    }

    function hasItem(id) {
        return barBlock.itemIds.indexOf(id) >= 0
    }

    function slotIdOf(item) {
        if (!item)
            return ""
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && s.loaderItem === item)
                return s.itemId
        }
        return ""
    }

    function ownerIdOf(item) {
        for (let it = item; it && it !== barBlock; it = it.parent) {
            const id = barBlock.slotIdOf(it)
            if (id !== "")
                return id
        }
        return ""
    }

    readonly property bool glideOn: BarLayout.glideHoverOn && !barBlock.editing
    property Item glideTarget: null

    function glideTo(item, on) {
        if (on) {
            glideClear.stop()
            barBlock.glideTarget = barBlock.glideOn ? item : null
        } else if (barBlock.glideTarget === item) {
            glideClear.restart()
        }
    }

    onGlideOnChanged: if (!barBlock.glideOn) barBlock.glideTarget = null

    Timer {
        id: glideClear
        interval: 70
        onTriggered: barBlock.glideTarget = null
    }

    function itemFor(id) {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemId === id)
                return s.loaderItem
        }
        return null
    }

    function flightItems() {
        const out = []
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemShown && s.loaderItem)
                out.push({ id: s.itemId, item: s.loaderItem, slot: s })
        }
        return out
    }

    function sourceFrom(item) {
        barBlock.plateFrom(item)
        if (item) {
            const r = item.mapToItem(barBlock, 0, 0, item.width, item.height)
            barBlock.srcX = r.x
            barBlock.srcW = r.width
            return
        }
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemId === "workspaces") {
                barBlock.srcX = barBlock.pad + s.x
                barBlock.srcW = s.width
                return
            }
        }
        barBlock.srcX = 0
        barBlock.srcW = barBlock.width
    }

    function checkSettled() {
        if (tabXAnim.running || tabWAnim.running || tabHAnim.running)
            return
        if (barBlock.closing && barBlock.revealMode !== "") {
            barBlock.tabSnap = true
            barBlock.revealMode = ""
            barBlock.tabSnap = false
        }
        if (!barBlock.closing) {
            barBlock.growLive = false
            barBlock.startFollow()
            return
        }
        if (barBlock.tabH > barBlock.barH + 0.5)
            return
        barBlock.growLive = false
        barBlock.lastKind = ""
        barBlock.openerId = ""
        if (barBlock.pendingKind === "")
            return
        const k = barBlock.pendingKind
        const it = barBlock.pendingItem
        const c = barBlock.pendingClicked
        barBlock.pendingKind = ""
        barBlock.pendingItem = null
        Qt.callLater(() => barBlock.beginOpen(k, it, c))
    }

    function flushSource(kind) {
        const w = barBlock.alongOf(kind)
        const cx = barBlock.srcX + barBlock.srcW / 2
        const tx = barBlock.alignX(w, cx)
        const pinned = Math.abs(tx - (cx - w / 2)) > 0.5
        let l = barBlock.srcX
        let r = barBlock.srcX + barBlock.srcW
        if (pinned && Math.abs(tx) <= 0.5)
            l = Math.min(l, 0)
        if (pinned && Math.abs(tx + w - barBlock.width) <= 0.5)
            r = Math.max(r, barBlock.width)
        barBlock.srcX = l
        barBlock.srcW = r - l
    }

    function snapSource(item, kind) {
        barBlock.tabSnap = true
        barBlock.sourceFrom(item)
        barBlock.flushSource(kind)
        barBlock.tabSnap = false
    }

    function shownItemFor(id) {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemId === id)
                return s.itemShown ? s.loaderItem : null
        }
        return null
    }

    function anchorSource(id, kind) {
        const it = barBlock.shownItemFor(id)
        if (it) {
            barBlock.sourceFrom(it)
            barBlock.flushSource(kind)
            return
        }
        barBlock.plateFrom(null)
        const w = barBlock.alongOf(kind)
        barBlock.srcX = barBlock.alignX(w, barBlock.width / 2)
        barBlock.srcW = w
    }

    function resyncSource() {
        const k = barBlock.panelKind
        const snap = barBlock.tabH <= barBlock.barH + 0.5
        if (k === "osd" && barBlock.osdHost) {
            barBlock.tabSnap = snap
            barBlock.anchorSource(BarLayout.osdHostItem, k)
            barBlock.tabSnap = false
            return
        }
        if (k === "launcher") {
            if (ServiceLauncher.position === "block") {
                barBlock.tabSnap = snap
                barBlock.plateFrom(null)
                barBlock.srcX = 0
                barBlock.srcW = barBlock.width
                barBlock.flushSource("launcher")
                barBlock.tabSnap = false
                return
            }
            const it = barBlock.itemFor("launcher")
            if (snap) {
                barBlock.snapSource(it, "launcher")
            } else {
                barBlock.sourceFrom(it)
                barBlock.flushSource("launcher")
            }
            return
        }
        const item = BarLayout.panelItemHost(k) && barBlock.hasItem(k) ? barBlock.itemFor(k) : null
        if (snap) {
            barBlock.snapSource(item, k)
        } else {
            barBlock.sourceFrom(item)
            barBlock.flushSource(k)
        }
    }

    readonly property bool dockRevealing: !!barBlock.frame && (barBlock.frame.reveal ?? 1) < 0.999
    readonly property bool launcherOnBlock: barBlock.panelKind === "launcher" && ServiceLauncher.position === "block"
    onWidthChanged: if ((barBlock.isSys(barBlock.panelKind) || barBlock.launcherOnBlock) && !barBlock.dockRevealing) barBlock.resyncSource()
    onDockRevealingChanged: if (!barBlock.dockRevealing && (barBlock.isSys(barBlock.panelKind) || barBlock.launcherOnBlock)) barBlock.resyncSource()

    function beginOpen(kind, item, clicked) {
        if (barBlock.editMode)
            return
        if (barBlock.tabOpen) {
            barBlock.sourceFrom(item)
            barBlock.flushSource(kind)
            barBlock.openerId = barBlock.slotIdOf(item)
            barBlock.heroOpener = barBlock.openerId === "" ? barBlock.ownerIdOf(item) : ""
            if (clicked) {
                barBlock.clickedKind = kind
            } else {
                barBlock.clickedKind = ""
                barBlock.hoverKind = kind
            }
            return
        }
        barBlock.snapSource(item, kind)
        barBlock.takeHandoff(kind)
        barBlock.openerId = barBlock.slotIdOf(item)
        barBlock.heroOpener = barBlock.openerId === "" ? barBlock.ownerIdOf(item) : ""
        if (clicked)
            barBlock.clickedKind = kind
        else
            barBlock.hoverKind = kind
    }

    function yieldPanel() {
        const k = barBlock.panelKind
        if (k === "" || barBlock.isTransient(k) || barBlock.editMode)
            return
        if (barBlock.sysKindNow() === k) {
            if (k === "clipboard")
                GlobalStates.clipboardOpen = false
            else if (k === "wallpaper")
                GlobalStates.wallpaperOpen = false
            return
        }
        if (k === "launcher" && GlobalStates.appLauncherOpen) {
            GlobalStates.appLauncherOpen = false
            return
        }
        barBlock.closePanel()
    }

    Connections {
        target: layout
        function onPanelYield(from) {
            if (from !== barBlock)
                barBlock.yieldPanel()
        }
    }

    function hoverOpen(kind, item) {
        if (barBlock.editMode || barBlock.clickedKind !== "")
            return
        if (barBlock.panelKind !== "" && barBlock.panelKind !== kind && !barBlock.isTransient(barBlock.panelKind))
            return
        if (kind !== "dockPreview") {
            const owner = barBlock.ownerIdOf(item ?? null)
            if (owner !== "" && !BarLayout.isGroup(owner) && BarLayout.openOn(owner) !== "hover")
                return
        }
        if (barBlock.panelKind === kind) {
            barBlock.hoverKind = kind
            return
        }
        barBlock.beginOpen(kind, item ?? null, false)
    }

    Connections {
        target: GlobalStates
        function onPanelRequested(kind) {
            if (kind === "") {
                if (barBlock.clickedKind !== "")
                    barBlock.closePanel()
                return
            }
            const id = BarLayout.panelHostItem(kind)
            if (!layout.isPrimary || !barBlock.hasItem(id) || barBlock.clickedKind === kind)
                return
            const it = barBlock.itemFor(id)
            if (it)
                barBlock.openPanel(kind, it)
        }
    }

    function openPanel(kind, item) {
        if (barBlock.editMode)
            return
        if (barBlock.clickedKind === kind) {
            barBlock.closePanel()
            return
        }
        if (kind === "notifications" && barBlock.absorbIsland())
            return
        barBlock.beginOpen(kind, item ?? null, true)
    }

    function absorbIsland() {
        const h = BarLayout.panelHandoff
        if (h && h.kind === "notifications" && Date.now() - h.at < 600)
            return false
        const isl = BarLayout.notifIsland
        return !!isl && barBlock.sharedMotion && isl.absorbToShade()
    }

    function closePanel() {
        barBlock.pendingKind = ""
        barBlock.hoverKind = ""
        barBlock.clickedKind = ""
    }

    readonly property int trayCount: ServiceSystemTray.items ? ServiceSystemTray.items.values.length : 0
    property int trayOffset: 0
    readonly property int trayHidden: Math.max(0, barBlock.trayCount - barBlock.trayOffset)
    readonly property int trayCols: Math.max(1, Math.min(6, barBlock.trayHidden))
    readonly property int trayRows: Math.max(1, Math.ceil(barBlock.trayHidden / 6))
    property bool panelFlow: false
    function flowPanel(kind, on) {
        barBlock.panelFlow = on && barBlock.panelKind === kind && barBlock.shownKind === kind && !barBlock.tabMoving
    }
    property var trayMenuItem: null
    onTrayMenuItemChanged: heroes.release()
    readonly property bool trayMenuAlive: barBlock.trayMenuItem !== null && ServiceSystemTray.items
        && ServiceSystemTray.items.values.indexOf(barBlock.trayMenuItem) >= 0

    onTrayMenuAliveChanged: if (!barBlock.trayMenuAlive && barBlock.panelKind === "trayMenu") barBlock.closePanel()
    onTrayHiddenChanged: if (barBlock.trayHidden === 0 && barBlock.panelKind === "tray") barBlock.closePanel()

    function openTrayOverflow(source, limit, clicked) {
        if (barBlock.panelKind !== "tray")
            barBlock.trayOffset = Math.max(0, limit)
        if (clicked)
            barBlock.openPanel("tray", source)
        else
            barBlock.hoverOpen("tray", source)
    }

    function openTrayMenu(trayItem, source) {
        if (barBlock.editMode || !trayItem)
            return
        if (barBlock.panelKind === "trayMenu" && barBlock.trayMenuItem === trayItem) {
            barBlock.closePanel()
            return
        }
        barBlock.trayMenuItem = trayItem
        if (!source && barBlock.panelKind === "tray") {
            barBlock.clickedKind = "trayMenu"
            return
        }
        barBlock.beginOpen("trayMenu", source, true)
    }

    readonly property bool panelHeld: {
        if (GlobalStates.quickSettingsPage >= 0
                && GlobalStates.quickSettingsScreen === (barBlock.QsWindow.window?.screen?.name ?? ""))
            return true
        const it = barBlock.itemOf(barBlock.panelKind)
        return !!it && ((it.holdOpen ?? false) || (it.passwordPrompt ?? false))
    }

    readonly property var outsideCloseKinds: ["sound", "network", "bluetooth", "brightness", "powerMode", "power", "windowInfo", "wsDial",
        "battery", "phoneStatus", "phoneNotifs", "phoneCall", "soundscape", "notifications", "weather", "claudeCode",
        "dashboard", "calendar", "more", "musicPoster", "musicDial",
        "musicSources", "musicBeads", "musicDevelop", "musicShape", "cpu", "memory", "wiz"]

    HyprlandFocusGrab {
        windows: [QsWindow.window]
        active: !GlobalStates.capturing && (barBlock.panelKind === "trayMenu" || barBlock.panelKind === "dockMenu"
            || (barBlock.outsideCloseKinds.indexOf(barBlock.panelKind) >= 0
                && barBlock.clickedKind === barBlock.panelKind
                && !barBlock.panelHeld)
            || (barBlock.panelKind === "tray" && barBlock.clickedKind === "tray")
            || ((barBlock.panelKind === "clipboard" || barBlock.panelKind === "wallpaper")
                && barBlock.sysKind === barBlock.panelKind
                && !barBlock.panelHeld && !GlobalStates.panelHold && !GlobalStates.fileDialogOpen))
        onCleared: {
            if (barBlock.panelHeld || GlobalStates.capturing)
                return
            if (barBlock.sysKind === "clipboard" && !GlobalStates.panelHold && !GlobalStates.fileDialogOpen) {
                GlobalStates.clipboardOpen = false
                return
            }
            if (barBlock.sysKind === "wallpaper" && !GlobalStates.panelHold && !GlobalStates.fileDialogOpen) {
                GlobalStates.wallpaperOpen = false
                return
            }
            if (["trayMenu", "dockMenu", "tray"].indexOf(barBlock.panelKind) >= 0 || barBlock.outsideCloseKinds.indexOf(barBlock.panelKind) >= 0)
                barBlock.closePanel()
        }
    }

    BarPanelSizes {
        id: sizes
        block: barBlock
    }

    function kindWidth(k) {
        return sizes.widthOf(k)
    }

    function contentHeight(k) {
        return sizes.heightOf(k)
    }

    function heightCap(k) {
        return sizes.heightCap(k)
    }

    readonly property bool closing: barBlock.panelKind === ""
    property bool motionClosing: true
    readonly property string animKind: barBlock.motionClosing ? barBlock.lastKind : barBlock.panelKind
    readonly property bool panelMotion: barBlock.animKind !== ""
    readonly property bool quickMotion: barBlock.panelMotion && barBlock.animKind === "osd"
    readonly property bool caeStyle: !barBlock.merged && !barBlock.floating && !barBlock.drawer
    readonly property bool glideMotion: barBlock.panelMotion && (barBlock.drawer || barBlock.growStyle && !barBlock.quickMotion)
    readonly property int sizeDuration: barBlock.glideMotion ? (barBlock.motionClosing ? M3Motion.morph.closeDuration : M3Motion.scaled(400))
        : barBlock.quickMotion ? M3Motion.scaled(barBlock.motionClosing ? 240 : 380)
        : barBlock.panelMotion && !barBlock.motionClosing
        ? M3Motion.panel.openDuration : M3Motion.spatialDuration("fast")
    readonly property var sizeCurve: !barBlock.panelMotion ? M3Motion.spatialCurve("fast")
        : barBlock.glideMotion ? M3Motion.morph.curve
        : barBlock.quickMotion ? (barBlock.motionClosing ? [0.3, 0.0, 1.0, 1.0, 1, 1] : [0.05, 0.7, 0.1, 1.0, 1, 1])
        : barBlock.motionClosing ? M3Motion.panel.closeCurve
        : M3Motion.panel.openCurve

    readonly property int spanDuration: barBlock.panelMotion && barBlock.motionClosing && !barBlock.quickMotion
        && !barBlock.glideMotion ? M3Motion.panel.closeDuration : barBlock.sizeDuration
    readonly property var spanCurve: barBlock.sizeCurve
    readonly property int dropDuration: barBlock.spanDuration
    readonly property var dropCurve: barBlock.sizeCurve

    readonly property real openAcross: barBlock.heightFollow ? acrossFollow.shown
        : barBlock.acrossOf(barBlock.shownKind) + barBlock.tuckShown
    readonly property bool growStyle: barBlock.panelStyle === "attached" && !barBlock.drawer
    readonly property bool growGate: !barBlock.editMode && (barBlock.drawer || barBlock.growStyle && !barBlock.quickMotion)
    property bool growLive: false
    property bool growDirty: false
    property real growText: 1
    readonly property bool growStill: barBlock.growLive && !barBlock.panelSwap
    readonly property real growSoft: barBlock.growLive && !barBlock.merged
        ? Math.max(0, 1 - Math.max(0, barBlock.tabH - barBlock.barH) / Math.max(1, Math.min(barBlock.drawer ? 320 : 120, heroes.span))) : 0
    onGrowLiveChanged: {
        barBlock.growDirty = false
        if (!barBlock.growLive && barBlock.frame && barBlock.frame.markTabs)
            barBlock.frame.markTabs()
    }

    Connections {
        target: barBlock.growLive ? barBlock.Window.window : null
        function onAfterAnimating() {
            if (!barBlock.growDirty)
                return
            barBlock.growDirty = false
            if (barBlock.frame && barBlock.frame.syncTabs)
                barBlock.frame.syncTabs()
        }
    }
    readonly property real contentDrift: barBlock.morphRide && !barBlock.pouring ? Math.round((barBlock.shownKind !== "" ? 8 : 6) * (1 - barBlock.contentT)) : 0

    SequentialAnimation {
        id: growInAnim
        PauseAnimation { duration: M3Motion.scaled(96) + barBlock.sealLead }
        NumberAnimation {
            target: barBlock
            property: "growText"
            to: 1
            duration: M3Motion.scaled(185)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.3, 0, 0.1, 1, 1, 1]
        }
    }

    NumberAnimation {
        id: growOutAnim
        target: barBlock
        property: "growText"
        to: 0
        duration: M3Motion.scaled(45)
    }

    function growContent(k, fresh) {
        const opening = k !== ""
        if (opening && !fresh && barBlock.tabOpen && !growOutAnim.running && !(barBlock.growLive && barBlock.shownKind === ""))
            return
        const shown = barBlock.tabOpen && !fresh ? Math.max(0, Math.min(1, barBlock.contentT)) : 0
        growInAnim.stop()
        growOutAnim.stop()
        barBlock.growLive = barBlock.growGate && (opening || barBlock.tabOpen)
        if (!barBlock.growLive)
            return
        barBlock.growText = shown
        if (opening)
            growInAnim.start()
        else
            growOutAnim.start()
    }

    readonly property real panelCorner: {
        const own = BarLayout.panelRadius(barBlock.shownKind !== "" ? barBlock.shownKind : barBlock.lastKind)
        return own >= 0 ? own : barBlock.isPill && !barBlock.floating ? barBlock.pillRadius
            : barBlock.frame ? barBlock.frame.disX : 0
    }
    readonly property real snapReach: barBlock.frame && barBlock.frame.tabPullFor
        ? barBlock.frame.tabPullFor(barBlock) : barBlock.panelCorner
    function snapInL(x) {
        return x > 0.5 && x < barBlock.snapReach && barBlock.absX >= barBlock.spanL - 0.5
    }
    function snapInR(r) {
        const g = barBlock.width - r
        return g > 0.5 && g < barBlock.snapReach && barBlock.absX + barBlock.width <= barBlock.spanR + 0.5
    }
    readonly property real tabNaturalW: alongFollow.following ? alongFollow.shown : barBlock.alongOf(barBlock.shownKind)
    function mergedSnap(x, w) {
        if (barBlock.sealed)
            return barBlock.frame.sealShift(barBlock, x, w)
        if (!barBlock.merged)
            return x
        const reach = barBlock.snapReach
        const sl = barBlock.spanL - barBlock.absX
        const sr = barBlock.spanR - barBlock.absX - w
        let s = x
        if (x < -0.5 && x > -reach)
            s = 0
        else if (x + w > barBlock.width + 0.5 && x + w < barBlock.width + reach)
            s = barBlock.width - w
        return s >= sl - 0.5 && s <= sr + 0.5 ? s : x
    }

    function isTransient(k) {
        return k === "osd"
    }

    readonly property var bodyMap: barBlock.frame && barBlock.frame.panelBodies ? barBlock.frame.panelBodies : ({})
    readonly property bool avoids: !barBlock.editMode && !!barBlock.frame && !!barBlock.frame.obstaclesFor
    readonly property var obstacles: barBlock.avoids
        ? barBlock.frame.obstaclesFor(barBlock.blockId, barBlock.bodyMap, barBlock.isTransient(barBlock.shownKind)) : []
    readonly property var transientObstacles: barBlock.avoids
        ? barBlock.frame.obstaclesFor(barBlock.blockId, barBlock.bodyMap, true) : []
    readonly property real panelGap: 16

    function avoidX(x, w, obs, loose) {
        if (!obs.length)
            return { x: x, ok: true, host: "" }
        const corner = barBlock.floating ? 0 : barBlock.panelCorner
        const sl = barBlock.spanL - barBlock.absX + barBlock.sideInset
        const sr = barBlock.spanR - barBlock.absX - w - barBlock.sideInset
        const minOverlap = loose ? -Infinity : Math.min(24, barBlock.width / 2)
        const fits = cx => {
            if (cx < sl - 0.5 || cx > sr + 0.5)
                return false
            const L = !barBlock.sealed && barBlock.snapInL(cx) ? 0 : cx
            const R = !barBlock.sealed && barBlock.snapInR(cx + w) ? barBlock.width : cx + w
            if (Math.min(R, barBlock.width) - Math.max(L, 0) < minOverlap)
                return false
            for (const o of obs) {
                const lo = o.l - barBlock.absX
                const ro = o.r - barBlock.absX
                if ((lo + ro) / 2 >= (L + R) / 2) {
                    const need = o.gap ?? barBlock.panelGap + (R < barBlock.width - 0.5 ? corner : 0) + (o.il ? corner : 0)
                    if (lo - R < need)
                        return false
                } else {
                    const need = o.gap ?? barBlock.panelGap + (L > 0.5 ? corner : 0) + (o.ir ? corner : 0)
                    if (L - ro < need)
                        return false
                }
            }
            return true
        }
        if (fits(x))
            return { x: x, ok: true, host: "" }
        const cands = []
        for (const o of obs) {
            const lo = o.l - barBlock.absX
            const ro = o.r - barBlock.absX
            const g = o.gap ?? barBlock.panelGap
            for (const extra of [0, corner, 2 * corner]) {
                cands.push(ro + g + extra)
                cands.push(lo - g - extra - w)
            }
        }
        cands.sort((a, b) => Math.abs(a - x) - Math.abs(b - x))
        for (const c of cands) {
            if (fits(c))
                return { x: c, ok: true, host: "" }
        }
        let host = ""
        let best = 0
        for (const o of obs) {
            if (o.transient)
                continue
            const ov = Math.min(x + w, o.r - barBlock.absX) - Math.max(x, o.l - barBlock.absX)
            if (host === "" || ov > best) {
                host = o.id
                best = ov
            }
        }
        return { x: x, ok: false, host: host }
    }

    readonly property real tabBaseX: {
        const w = barBlock.tabNaturalW
        const x = barBlock.naturalX()
        if (barBlock.obstacles.length === 0)
            return x
        return barBlock.avoidX(x, w, barBlock.obstacles).x
    }
    readonly property var crossObstacles: !barBlock.vertical && !barBlock.editMode && barBlock.shownKind !== ""
        && barBlock.frame && barBlock.frame.crossFor ? barBlock.frame.crossFor(barBlock) : []
    readonly property real pushShift: barBlock.frame && barBlock.frame.pushPlan ? (barBlock.frame.pushPlan.shift[barBlock.blockId] ?? 0) : 0
    readonly property real tabNaturalX: barBlock.tabPreX + barBlock.pushShift
    readonly property real tabPreX: barBlock.crossObstacles.length === 0 ? barBlock.tabBaseX
        : barBlock.avoidX(barBlock.tabBaseX, barBlock.tabNaturalW, barBlock.obstacles.concat(barBlock.crossObstacles), barBlock.floating).x

    function centerOfItem(id) {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemId === id)
                return barBlock.pad + s.x + s.width / 2
        }
        return barBlock.width / 2
    }

    readonly property string transientWant: barBlock.osdWant ? "osd" : ""
    readonly property string tuckHost: {
        const k = barBlock.transientWant
        if (k === "" || barBlock.transientObstacles.length === 0)
            return ""
        const w = barBlock.kindWidth(k)
        const cx = barBlock.centerOfItem(BarLayout.osdHostItem)
        const x = barBlock.mergedSnap(barBlock.alignX(w, cx), w)
        const r = barBlock.avoidX(x, w, barBlock.transientObstacles)
        return r.ok ? "" : r.host
    }

    readonly property bool selfTuck: barBlock.transientWant !== "" && barBlock.shownKind !== ""
        && !barBlock.isTransient(barBlock.shownKind) && !barBlock.closing
    readonly property var tuckers: {
        if (barBlock.shownKind === "" || barBlock.closing)
            return []
        const out = barBlock.selfTuck ? [barBlock] : []
        if (barBlock.frame && barBlock.frame.visibleBlocks)
            for (const b of barBlock.frame.visibleBlocks)
                if (b !== barBlock && b.tuckHost === barBlock.blockId)
                    out.push(b)
        return out
    }
    readonly property bool tuckOsd: barBlock.tuckers.some(b => b.osdWant)
    readonly property real tuckH: !tuckRow.item ? 0 : 60
    property real tuckShown: barBlock.tuckH
    Behavior on tuckShown { SpatialAnim { speed: "fast" } }

    function syncBody() {
        if (!barBlock.frame || !barBlock.frame.setBody)
            return
        if (barBlock.shownKind === "" || barBlock.closing || barBlock.editMode) {
            barBlock.frame.clearBody(barBlock.blockId)
            return
        }
        const fil = !barBlock.floating
        barBlock.frame.setBody(barBlock.blockId, barBlock.absX + barBlock.tabTargetX,
                               barBlock.absX + barBlock.tabTargetX + barBlock.tabTargetW,
                               fil && barBlock.tabTargetX > 0.5,
                               fil && barBlock.tabTargetX + barBlock.tabTargetW < barBlock.width - 0.5,
                               barBlock.isTransient(barBlock.shownKind))
    }
    function queueSync() {
        Qt.callLater(barBlock.syncBody)
    }
    onTabTargetXChanged: {
        barBlock.queueSync()
        if (barBlock.shownKind !== "")
            barBlock.heldX = barBlock.tabTargetX
    }
    onTabTargetWChanged: {
        barBlock.queueSync()
        if (barBlock.shownKind !== "")
            barBlock.heldW = barBlock.tabTargetW
    }
    onAbsXChanged: barBlock.queueSync()
    onClosingChanged: barBlock.queueSync()
    Component.onDestruction: {
        if (barBlock.frame && barBlock.frame.clearBody)
            barBlock.frame.clearBody(barBlock.blockId)
        if (layout.isPrimary && BarLayout.familyLiveHost === barBlock.blockId)
            BarLayout.familyLiveHost = ""
        if (BarLayout.osdBlock === barBlock)
            BarLayout.osdBlock = null
    }
    readonly property real tabTargetW: {
        let l = barBlock.tabNaturalX
        let r = l + barBlock.tabNaturalW
        if (!barBlock.sealed && barBlock.snapInL(l))
            l = 0
        if (!barBlock.sealed && barBlock.snapInR(r))
            r = barBlock.width
        return r - l
    }
    readonly property real sideInset: barBlock.floating ? barBlock.panelGapSetting : 0

    function alignX(w, cx) {
        const x = cx - w / 2
        const sl = barBlock.spanL - barBlock.absX + barBlock.sideInset
        const sr = barBlock.spanR - barBlock.absX - w - barBlock.sideInset
        if (w <= barBlock.width) {
            const bl = Math.max(0, sl)
            const br = Math.min(barBlock.width - w, sr)
            if (bl <= br)
                return Math.max(bl, Math.min(br, x))
        }
        if (sr < sl)
            return Math.max(Math.min(sl, barBlock.spanF - barBlock.absX), sr)
        return Math.max(sl, Math.min(sr, x))
    }

    readonly property real tabTargetX: !barBlock.sealed && barBlock.snapInL(barBlock.tabNaturalX) ? 0 : barBlock.tabNaturalX
    readonly property real srcEdgeX: barBlock.snapInL(barBlock.srcX) ? 0 : barBlock.srcX
    readonly property real srcEdgeW: (barBlock.snapInR(barBlock.srcX + barBlock.srcW) ? barBlock.width : barBlock.srcX + barBlock.srcW)
        - barBlock.srcEdgeX

    property string revealMode: ""
    property real revealX: 0
    property real revealW: 0
    property real revealH: 0

    function revealFor(k) {
        const w = barBlock.alongOf(k)
        const x = barBlock.sealed ? barBlock.mergedSnap(barBlock.alignX(w, barBlock.sealCentre(w)), w)
            : barBlock.alignX(w, barBlock.srcX + barBlock.srcW / 2)
        const sl = barBlock.spanL - barBlock.absX
        const sr = barBlock.spanR - barBlock.absX
        const atStart = Math.abs(x - sl) <= 0.5
        const atEnd = Math.abs(x + w - sr) <= 0.5
        const farEdge = barBlock.acrossOf(k) >= barBlock.panelRoom - 1
        barBlock.revealX = barBlock.drawer && barBlock.snapInL(x) ? 0 : x
        barBlock.revealW = (barBlock.drawer && barBlock.snapInR(x + w) ? barBlock.width : x + w) - barBlock.revealX
        barBlock.revealH = barBlock.barH + barBlock.acrossOf(k)
        if (barBlock.isPill)
            return barBlock.sealed ? "across" : ""
        return atStart && atEnd ? "across" : farEdge && atStart ? "start" : farEdge && atEnd ? "end"
            : barBlock.drawer ? "across" : ""
    }

    readonly property bool drawer: barBlock.flatT > 0.5 && !barBlock.isPill && !barBlock.floating && !barBlock.merged

    property real heldX: 0
    property real heldW: 0
    property bool gooSnap: false
    property int snapKick: 0

    function naturalX() {
        const w = barBlock.tabNaturalW
        const cx = barBlock.centred ? barBlock.frameW / 2 - barBlock.absX
            : (barBlock.merged || barBlock.sealed) && w > barBlock.width ? barBlock.width / 2 : barBlock.srcX + barBlock.srcW / 2
        return barBlock.mergedSnap(barBlock.alignX(w, cx), w)
    }

    function snapShut() {
        if (barBlock.pourLayer)
            barBlock.pourLayer.drop()
        tabXAnim.stop()
        tabWAnim.stop()
        tabHAnim.stop()
        gooAnim.stop()
        barBlock.tabSnap = true
        barBlock.gooSnap = true
        barBlock.revealMode = ""
        barBlock.snapKick++
        barBlock.gooSnap = false
        barBlock.tabSnap = false
    }

    readonly property bool morphHold: barBlock.morphFloat && barBlock.shownKind === "" && barBlock.goo > 0.001 && barBlock.gooW > 0
    property real tabX: { barBlock.snapKick; return barBlock.shownKind !== "" ? barBlock.tabTargetX
        : barBlock.morphHold ? barBlock.gooX
        : barBlock.revealMode === "" ? barBlock.srcEdgeX
        : barBlock.revealMode === "end" ? barBlock.revealX + barBlock.revealW : barBlock.revealX }
    property real tabW: { barBlock.snapKick; return barBlock.shownKind !== "" ? barBlock.tabTargetW
        : barBlock.morphHold ? barBlock.gooW
        : barBlock.revealMode === "" ? barBlock.srcEdgeW
        : barBlock.revealMode === "across" ? barBlock.revealW : 0 }
    property bool heightFollow: false
    property bool followLock: false
    onLiveAcrossChanged: {
        if (barBlock.shownKind !== "" && barBlock.liveAcross > 1)
            heroes.span = barBlock.liveAcross
        barBlock.rememberHeight()
    }
    readonly property real liveAcross: barBlock.shownKind !== "" ? barBlock.acrossOf(barBlock.shownKind) + barBlock.tuckShown : 0

    function startFollow() {
        if (barBlock.heightFollow || barBlock.shownKind === "" || barBlock.closing)
            return
        barBlock.followLock = true
        acrossFollow.begin()
        if (barBlock.vertical)
            alongFollow.begin()
        barBlock.heightFollow = true
        barBlock.rememberHeight()
    }

    readonly property var memoKinds: ["notifications"]
    property var heightMemo: ({})
    property var memoItems: ({})
    readonly property real memoLive: {
        const k = barBlock.shownKind
        if (!barBlock.heightFollow || barBlock.memoKinds.indexOf(k) < 0)
            return 0
        const it = barBlock.itemOf(k)
        return it ? it.implicitHeight : 0
    }
    onMemoLiveChanged: barBlock.rememberHeight()

    function measured(k, fallback) {
        const it = barBlock.itemOf(k)
        if (barBlock.memoKinds.indexOf(k) >= 0 && !(barBlock.heightFollow && barBlock.shownKind === k)) {
            if (it && barBlock.memoItems[k] === it)
                return it.implicitHeight
            const m = barBlock.heightMemo[k]
            if (m !== undefined)
                return m
        }
        return it ? it.implicitHeight : fallback
    }

    function rememberHeight() {
        const k = barBlock.shownKind
        if (!barBlock.heightFollow || barBlock.memoKinds.indexOf(k) < 0)
            return
        const it = barBlock.itemOf(k)
        if (!it)
            return
        if (barBlock.memoItems[k] !== it) {
            const items = Object.assign({}, barBlock.memoItems)
            items[k] = it
            barBlock.memoItems = items
        }
        if (barBlock.heightMemo[k] === it.implicitHeight)
            return
        const m = Object.assign({}, barBlock.heightMemo)
        m[k] = it.implicitHeight
        barBlock.heightMemo = m
    }

    function stopFollow() {
        if (!barBlock.heightFollow)
            return
        barBlock.followLock = false
        barBlock.heightFollow = false
        acrossFollow.end()
        alongFollow.end()
    }

    BarFollow {
        id: acrossFollow
        live: barBlock.liveAcross
    }

    BarFollow {
        id: alongFollow
        live: barBlock.vertical ? barBlock.alongOf(barBlock.shownKind) : 0
    }

    readonly property real tabH: Math.max(barBlock.barH, barBlock.tabHRaw)
    property bool swapSlide: false
    property int swapDir: 0
    property real tabHRaw: { barBlock.snapKick; return barBlock.shownKind !== "" ? barBlock.barH + (barBlock.sealWait ? 0 : barBlock.openAcross)
        : barBlock.morphHold ? barBlock.barH + barBlock.gooH
        : barBlock.revealMode === "start" || barBlock.revealMode === "end" ? barBlock.revealH : barBlock.barH }
    readonly property bool morphSnap: barBlock.morphFloat && (barBlock.goo < 0.999 || barBlock.shownKind === "")
    Behavior on tabX {
        enabled: !barBlock.tabSnap && !barBlock.resizing && !barBlock.panelFlow && !alongFollow.moving && !barBlock.morphSnap
        NumberAnimation {
            id: tabXAnim
            duration: barBlock.spanDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: barBlock.spanCurve
            onRunningChanged: if (!running) barBlock.checkSettled()
        }
    }
    Behavior on tabW {
        enabled: !barBlock.tabSnap && !barBlock.resizing && !barBlock.panelFlow && !alongFollow.moving && !barBlock.morphSnap
        NumberAnimation {
            id: tabWAnim
            duration: barBlock.spanDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: barBlock.spanCurve
            onRunningChanged: if (!running) barBlock.checkSettled()
        }
    }
    Behavior on tabHRaw {
        enabled: !barBlock.tabSnap && !barBlock.resizing && !barBlock.panelFlow && !barBlock.followLock && !barBlock.morphSnap
        NumberAnimation {
            id: tabHAnim
            duration: barBlock.dropDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: barBlock.dropCurve
            onRunningChanged: if (!running) barBlock.checkSettled()
        }
    }
    readonly property bool tabMoving: tabXAnim.running || tabWAnim.running || tabHAnim.running
    readonly property bool tabOpen: barBlock.shownKind !== "" || barBlock.tabH > barBlock.barH + 0.5
        || (barBlock.floating && barBlock.goo > 0.001)
    readonly property bool osdLive: barBlock.lastKind === "osd" && (barBlock.shownKind === "osd" || (barBlock.shownKind === "" && barBlock.tabOpen))
    onOsdLiveChanged: {
        if (barBlock.osdLive)
            BarLayout.osdBlock = barBlock
        else if (BarLayout.osdBlock === barBlock)
            BarLayout.osdBlock = null
    }
    function panelSceneRect() {
        return panelClip.mapToItem(null, 0, 0, panelClip.width, panelClip.height)
    }

    readonly property real tabPathH: barBlock.tabH + (barBlock.merged ? barBlock.floatGap : 0)

    function slotShift(listIndex) {
        const e = barBlock.editor
        if (!e || e.mode !== "item" || listIndex < 0)
            return 0
        const g = e.dragW + barBlock.gap
        const src = e.fromBlock === barBlock.blockId
        const tgt = e.dropBlock === barBlock.blockId && !e.overDrawer
        if (src && listIndex === e.fromIndex)
            return 0
        let s = 0
        let j = listIndex
        if (src && listIndex > e.fromIndex) {
            s -= g
            j = listIndex - 1
        }
        if (tgt && j >= e.dropIndex)
            s += g
        return s
    }

    readonly property real dragExtra: {
        const e = barBlock.editor
        if (!e || e.mode !== "item")
            return 0
        const g = e.dragW + barBlock.gap
        return (e.dropBlock === barBlock.blockId && !e.overDrawer ? g : 0)
             - (e.fromBlock === barBlock.blockId ? g : 0)
    }

    function appGeom() {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (!s || s.leaving || BarLayout.baseId(s.itemId) !== "dockApps" || !s.loaderItem)
                continue
            const it = s.loaderItem
            const base = barBlock.absX + barBlock.pad + s.x + s.contentStart
            return {
                x: base,
                w: s.contentWidth,
                apps: it.appRects.map(r => ({ appId: r.appId, pinned: r.pinned, x: base + r.x, w: r.w }))
            }
        }
        return null
    }

    function slotUnder(localX) {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (!s || !s.visible || s.leaving)
                continue
            const left = barBlock.pad + s.x
            if (localX >= left - barBlock.gap / 2 && localX <= left + s.width + barBlock.gap / 2)
                return s
        }
        return null
    }

    function itemSpans() {
        const out = []
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (!s || s.leaving || !s.itemShown || s.width < 1)
                continue
            out.push({ l: barBlock.pad + s.x, r: barBlock.pad + s.x + s.width })
        }
        return out.sort((a, b) => a.l - b.l)
    }

    function dropIndexAt(localX) {
        const e = barBlock.editor
        const src = e.fromBlock === barBlock.blockId
        const g = e.dragW + barBlock.gap
        let n = 0
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (!s || s.leaving || s.listIndex < 0)
                continue
            if (src && s.listIndex === e.fromIndex)
                continue
            const shift = (src && s.listIndex > e.fromIndex) ? -g : 0
            if (barBlock.pad + s.x + shift + s.width / 2 < localX)
                n++
        }
        return n
    }

    readonly property Item rowItem: itemRow
    property real flipK: 0
    property real flipDX: 0
    property real flipDW: 0
    readonly property real flipX: barBlock.flipDX * barBlock.flipK
    readonly property real flipW: barBlock.flipDW * barBlock.flipK

    NumberAnimation {
        id: flipAnim
        target: barBlock
        property: "flipK"
        to: 0
        duration: M3Motion.scaled(380)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
    }

    function flipReset() {
        flipAnim.stop()
        barBlock.flipK = 0
        barBlock.flipDX = 0
        barBlock.flipDW = 0
    }

    function flipGo() {
        if (Math.abs(barBlock.flipDX) < 0.5 && Math.abs(barBlock.flipDW) < 0.5)
            barBlock.flipReset()
        else
            flipAnim.restart()
    }

    function slotSpots() {
        const out = []
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving)
                out.push({ id: s.itemId, slot: s, x: barBlock.pad + s.x + s.nudge })
        }
        return out
    }

    function slotGone(id) {
        Qt.callLater(() => {
            BarLayout.dropLeaving(itemModel, barBlock.itemIds, "itemId", barBlock.itemLeaving, id)
            barBlock.slotRev++
        })
    }

    property int slotRev: 0

    readonly property var slotLayout: {
        barBlock.slotRev
        const xs = []
        let x = 0
        let before = 0
        for (let k = 0; k < itemRow.repeater.count; k++) {
            const o = itemRow.repeater.itemAt(k)
            const pc = o ? Math.min(1, o.pc) : 0
            x += barBlock.gap * Math.min(pc, before)
            xs.push(x)
            x += o ? o.width : 0
            before = Math.max(before, pc)
        }
        return { xs: xs, total: x }
    }

    readonly property int shownCount: {
        let n = 0
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.leaving && s.itemShown)
                n++
        }
        return n
    }

    readonly property real fixedWidth: {
        let w = barBlock.pad + barBlock.padR
        let before = 0
        for (let k = 0; k < itemRow.repeater.count; k++) {
            const o = itemRow.repeater.itemAt(k)
            if (!o)
                continue
            const pc = Math.min(1, o.pc)
            w += barBlock.gap * Math.min(pc, before)
            before = Math.max(before, pc)
            w += o.flexible ? (o.fixedPart + o.margin[0] + o.margin[1]) * pc : o.width
        }
        return w
    }

    readonly property string spotlitItem: {
        if (!barBlock.editing || !barBlock.editor)
            return ""
        const sel = barBlock.editor.selectedItem
        return (sel === "" || sel.indexOf("dash:") === 0 || !BarLayout.entry(sel) || !BarLayout.isPlaced(sel)) ? "" : sel
    }

    readonly property bool emptyInEdit: barBlock.editing && barBlock.itemIds.length === 0
    readonly property bool ghostBlock: !barBlock.editMode && BarLayout.anchorsOnlyIds(barBlock.itemIds)
    readonly property real naturalWidth: barBlock.emptyInEdit
        ? 96 + Math.max(0, barBlock.dragExtra)
        : barBlock.ghostBlock ? 0
        : barBlock.slotLayout.total + barBlock.pad + barBlock.padR + barBlock.dragExtra
    readonly property real widerPads: {
        const most = barBlock.frame ? barBlock.frame.disX ?? 0 : 0
        const side = r => Math.max(barBlock.sidePad(r, 0), barBlock.sidePad(r, most))
        return side(false) + side(true) - barBlock.pad - barBlock.padR
    }
    readonly property real squeezed: {
        barBlock.slotRev
        let n = 0
        for (let k = 0; k < itemRow.repeater.count; k++) {
            const o = itemRow.repeater.itemAt(k)
            if (o && o.loaderItem)
                n += (o.loaderItem.squeezed ?? 0) * Math.min(1, o.pc)
        }
        return n
    }
    readonly property real widestWidth: barBlock.emptyInEdit || barBlock.ghostBlock ? barBlock.naturalWidth
        : barBlock.naturalWidth + barBlock.widerPads + barBlock.squeezed
    readonly property real widestFixed: barBlock.fixedWidth + barBlock.widerPads
    readonly property real collapsedWidth: barBlock.maxWidth > 0
        ? Math.min(barBlock.naturalWidth, Math.max(barBlock.maxWidth, barBlock.fixedWidth))
        : barBlock.naturalWidth

    readonly property bool isDropTarget: !!barBlock.editor && (barBlock.editor.mode === "item"
        && barBlock.editor.dropBlock === barBlock.blockId && !barBlock.editor.overDrawer
        || barBlock.editor.mode === "block" && barBlock.editor.joinTarget === barBlock.blockId)
    readonly property bool isDraggedBlock: !!barBlock.editor && barBlock.editor.mode === "block"
        && barBlock.editor.fromBlock === barBlock.blockId

    readonly property bool wantedBase: !barBlock.leaving && SettingsConfig.settingsReady
        && (barBlock.editMode || barBlock.panelKind !== "" || barBlock.shownCount > 0)
    readonly property bool folded: !!barBlock.frame && !!barBlock.frame.foldIds
        && barBlock.frame.foldIds.indexOf(barBlock.blockId) >= 0
    readonly property bool wanted: !barBlock.folded && !barBlock.leaving && SettingsConfig.settingsReady
        && (barBlock.shownCount > 0 || barBlock.panelKind !== "" || barBlock.tabOpen || barBlock.dot.swept)
    property bool dotReady: false
    readonly property BarDot dot: BarDot {
        lead: 55
        tail: 60
        enterPace: 1.21
        enterDamping: 0.72
        exitPace: 1.58
        exitDamping: 1
        editing: barBlock.editMode
        reveal: barBlock.revealT
        onEmptied: barBlock.clearOut()
    }
    readonly property real pc: Math.max(0, barBlock.dot.room)
    onWantedChanged: barBlock.follow()

    function follow() {
        if (!barBlock.dotReady)
            return
        barBlock.dot.go(barBlock.wanted, BarLayout.settled
            || (BarLayout.placeLive && barBlock.leaving && BarLayout.placeSwift !== barBlock.blockId))
        if (!barBlock.wanted)
            return
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.wanted)
                s.dot.go(false, BarLayout.settled && barBlock.standing(s))
        }
    }

    function clearOut() {
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && !s.wanted && s.dot.on)
                s.dot.snap(false)
        }
        if (barBlock.leaving)
            barBlock.gone()
    }

    function standing(slot) {
        if (barBlock.pc <= 0.001)
            return false
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && s.pc > 0.001)
                return true
        }
        return slot.pc > 0.001
    }

    function holds(slot) {
        if (barBlock.pc <= 0.001)
            return false
        if (barBlock.leaving)
            return true
        if (barBlock.editMode)
            return false
        if (barBlock.shownCount === 0 && !barBlock.dot.swept)
            return true
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && s !== slot && s.wanted)
                return false
        }
        return true
    }

    readonly property bool slotsMoving: {
        barBlock.slotRev
        for (let i = 0; i < itemRow.repeater.count; i++) {
            const s = itemRow.repeater.itemAt(i)
            if (s && (s.dot.moving || s.innerMoving))
                return true
        }
        return false
    }

    readonly property real shapeT: Math.max(0, barBlock.dot.shape)
    readonly property bool arriving: barBlock.dot.room !== 1 || barBlock.dot.shape !== 1
    readonly property bool dotted: barBlock.arriving && barBlock.isPill && !barBlock.split && !barBlock.tabOpen
        && !(barBlock.frame && barBlock.frame.fillShown > 0)
    property real roomShift: 0
    readonly property real bodyW: !barBlock.dotted ? barBlock.width
        : barBlock.implicitWidth * Math.min(1, barBlock.shapeT)
          + Math.min(6, barBlock.implicitWidth * Math.max(0, barBlock.shapeT - 1))
    readonly property real bodyH: !barBlock.dotted ? barBlock.barH
        : Math.min(barBlock.barH * Math.max(1, Math.min(1.04, barBlock.shapeT)),
                   barBlock.bodyW * Math.max(1, barBlock.barH / Math.max(1, barBlock.implicitWidth)))
    readonly property real bodyX: !barBlock.dotted ? 0 : (barBlock.width - barBlock.bodyW) / 2 + barBlock.roomShift
    readonly property real contentShift: !barBlock.arriving ? 0
        : barBlock.bodyX + (barBlock.bodyW - barBlock.implicitWidth) / 2
    readonly property real bodyFade: {
        if (!barBlock.arriving || barBlock.split)
            return 1
        const full = barBlock.implicitWidth
        if (full <= barBlock.barH + 1)
            return barBlock.dot.smooth((barBlock.shapeT - 0.3) / 0.45)
        const inner = barBlock.slotLayout.total
        const free = full - inner
        const fits = free > 4 ? (barBlock.bodyW - inner - 4) / free * 1.6 : 0
        return barBlock.dot.smooth(Math.max(fits, (barBlock.shapeT - 0.94) / 0.06))
    }

    visible: barBlock.pc > 0.001
    z: editLayer.item && editLayer.item.gripHovered ? 1 : 0
    width: Math.max(0, barBlock.implicitWidth * barBlock.pc + barBlock.flipW)
    implicitWidth: barBlock.collapsedWidth
    implicitHeight: barBlock.barH
    readonly property bool tuckedAway: barBlock.frame && barBlock.frame.pushPlan ? !!barBlock.frame.pushPlan.hide[barBlock.blockId] : false
    property real tuckAwayT: barBlock.tuckedAway ? 1 : 0
    Behavior on tuckAwayT { EffectsAnim { speed: "fast" } }
    enabled: !barBlock.tuckedAway
    property real arrivalCo: 1
    opacity: (barBlock.isDraggedBlock ? 0.35 : 1) * (barBlock.tabOpen ? Math.min(1, barBlock.pc) : 1) * barBlock.hideT * (1 - barBlock.tuckAwayT) * barBlock.arrivalCo

    Behavior on implicitWidth {
        enabled: BarLayout.settled && barBlock.pc > 0.001 && !barBlock.dot.moving && !barBlock.slotsMoving
            && !(barBlock.maxWidth > 0 && !!barBlock.frame && barBlock.frame.arriving === true)
        NumberAnimation {
            duration: M3Motion.spatialDuration("fast")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
        }
    }

    onPanelKindChanged: {
        const k = barBlock.panelKind
        const fresh = k !== "" && barBlock.shownKind === "" && !barBlock.isTransient(k) && !barBlock.editMode
        if (layout.isPrimary) {
            if (barBlock.familyKinds.indexOf(k) >= 0)
                BarLayout.familyLiveHost = barBlock.blockId
            else if (BarLayout.familyLiveHost === barBlock.blockId)
                BarLayout.familyLiveHost = ""
        }
        const opening = k !== "" && !barBlock.tabOpen
        barBlock.motionClosing = k === ""
        if (k === "launcher" && (ServiceLauncher.position === "block" || barBlock.tabH <= barBlock.barH + 0.5
                || barBlock.shownKind !== "")) {
            barBlock.resyncSource()
            barBlock.openerId = ""
        } else if ((k === "clipboard" || k === "wallpaper") && barBlock.shownKind !== "") {
            barBlock.resyncSource()
            barBlock.openerId = ""
        } else if (barBlock.previewHost && k === GlobalStates.panelPreview) {
            const opener = barBlock.itemFor(barBlock.previewOpener(k))
            if (barBlock.tabH <= barBlock.barH + 0.5) {
                barBlock.snapSource(opener, k)
            } else {
                barBlock.sourceFrom(opener)
                barBlock.flushSource(k)
            }
            barBlock.openerId = ""
        } else if (k === "osd" && barBlock.osdHost) {
            barBlock.resyncSource()
            barBlock.openerId = ""
        } else if (barBlock.isSys(k) && barBlock.tabH <= barBlock.barH + 0.5) {
            barBlock.snapSource(BarLayout.panelItemHost(k) && barBlock.hasItem(k) ? barBlock.itemFor(k) : null, k)
            barBlock.openerId = ""
        }
        if (k !== "" && !barBlock.tabOpen) {
            barBlock.readySeal(k)
            const mode = barBlock.revealFor(k)
            barBlock.sealLead = barBlock.sealed ? barBlock.leadSeal() : 0
            barBlock.sealWait = barBlock.sealLead > 0
            if (barBlock.sealWait)
                sealTimer.restart()
            barBlock.tabSnap = true
            barBlock.revealMode = mode
            barBlock.tabSnap = false
        } else if (k !== "") {
            barBlock.revealMode = ""
        } else if ((barBlock.drawer || barBlock.sealed) && barBlock.revealMode !== "start" && barBlock.revealMode !== "end") {
            barBlock.tabSnap = true
            barBlock.revealX = barBlock.tabX
            barBlock.revealW = barBlock.tabW
            barBlock.revealMode = "across"
            barBlock.tabSnap = false
        }
        if (k !== "")
            barBlock.lastKind = k
        barBlock.stopFollow()
        barBlock.panelFlow = false
        barBlock.panelSwap = k !== "" && barBlock.shownKind !== ""
        const swapFrom = barBlock.tabX + barBlock.tabW / 2
        barBlock.growContent(k, opening)
        barBlock.gapGlide = barBlock.panelSwap && !barBlock.editMode
        barBlock.shownKind = k
        if (k !== "") {
            barBlock.heldX = barBlock.tabTargetX
            barBlock.heldW = barBlock.tabTargetW
        }
        barBlock.swapSlide = barBlock.panelSwap && !barBlock.quickMotion && !barBlock.editMode && Settings.panelSwapSlide
        if (barBlock.swapSlide) {
            const swapTo = barBlock.tabTargetX + barBlock.tabTargetW / 2
            barBlock.swapDir = swapTo > swapFrom + 1 ? 1 : swapTo < swapFrom - 1 ? -1 : 0
        }
        barBlock.showContent(k)
        if (k === "" && barBlock.sealWait) {
            sealTimer.stop()
            barBlock.sealWait = false
            Qt.callLater(barBlock.checkSettled)
        }
        if (k === "" && barBlock.handoffShutAt > 0 && Date.now() - barBlock.handoffShutAt < 800)
            barBlock.handoffSnap()
        if (fresh)
            layout.panelYield(barBlock)
    }

    function itemOf(k) {
        const s = barBlock.slots.find(x => x.kind === k && x.item)
        return s ? s.item : null
    }

    property string residentKind: ""
    property bool panelSwap: false
    readonly property var warmKinds: ["calendar", "weather"]
    property string warmKind: ""

    function keepsWarm(k) {
        return k !== "" && k === barBlock.warmKind
    }

    function preload(k) {
        if (k === "" || barBlock.editMode || barBlock.kindWidth(k) <= 0 || barBlock.slots.some(s => s.kind === k))
            return
        const idle = s => !s.shown && s.opacity < 0.02
        const cur = barBlock.slots[barBlock.curSlot]
        const target = barBlock.slots.find(s => s !== cur && s.kind === "")
            ?? barBlock.slots.find(s => s !== cur && idle(s))
            ?? (idle(cur) ? cur : null)
        if (target)
            target.kind = k
    }

    Timer {
        interval: 6000
        running: true
        onTriggered: {
            if (!layout.isPrimary || !barBlock.visible || barBlock.width <= 0)
                return
            if (barBlock.osdHost) {
                barBlock.warmKind = "osd"
                barBlock.residentKind = "osd"
                barBlock.preload("osd")
                return
            }
            const ids = barBlock.itemIds ?? []
            for (let i = 0; i < ids.length; i++) {
                const k = BarLayout.panelFor(ids[i])
                if (barBlock.warmKinds.indexOf(k) >= 0) {
                    barBlock.warmKind = k
                    barBlock.residentKind = k
                    barBlock.preload(k)
                    return
                }
            }
        }
    }

    function showContent(k) {
        if (k !== "")
            barBlock.residentKind = k
        const all = barBlock.slots
        if (k === "") {
            for (const s of all)
                s.shown = false
            return
        }
        const cur = all[barBlock.curSlot]
        let target = all.find(s => s.kind === k) ?? null
        if (!target && (cur.kind === "" || (!cur.shown && cur.opacity < 0.02)))
            target = cur
        if (!target)
            target = all.find(s => s !== cur && s.kind === "") ?? null
        if (!target) {
            const spare = all.filter(s => s !== cur)
            target = spare.reduce((a, b) => a.usedAt <= b.usedAt ? a : b)
        }
        if (target.kind !== k)
            target.kind = k
        target.usedAt = Date.now()
        target.shown = true
        for (const s of all) {
            if (s !== target)
                s.shown = false
        }
        barBlock.curSlot = all.indexOf(target)
    }


    onEditModeChanged: {
        barBlock.pendingKind = ""
        barBlock.clickedKind = ""
        barBlock.hoverKind = ""
        if (barBlock.editMode)
            barBlock.lastKind = ""
    }

    readonly property string dockAppId: dock.appId
    readonly property var dockAppEntry: dock.entry
    readonly property real dockPreviewCap: dock.previewCap
    readonly property real dockPreviewWidth: dock.previewWidth

    function dockSwapped() {
        heroes.swapDock()
    }

    function appEntered(entry, item) {
        dock.entered(entry, item)
    }

    function appExited() {
        dock.exited()
    }

    function appMenu(entry, item) {
        dock.menu(entry, item)
    }

    BarDockHover {
        id: dock
        block: barBlock
        hover: tabHover
    }

    ListModel { id: itemModel }

    onItemIdsChanged: {
        BarLayout.syncAnimated(itemModel, barBlock.itemIds, "itemId", barBlock.itemLeaving)
        barBlock.slotRev++
    }

    Component.onCompleted: {
        barBlock.lastInfo = barBlock.liveInfo
        BarLayout.syncModel(itemModel, barBlock.itemIds, "itemId", barBlock.itemLeaving)
        barBlock.slotRev++
        barBlock.dotReady = true
        barBlock.follow()
    }

    HoverHandler {
        id: blockHover
        onHoveredChanged: if (!hovered && !tabHover.hovered) barBlock.hoverKind = ""
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        enabled: !barBlock.editMode && !barBlock.leaving && barBlock.panelKind === "" && layout.isPrimary
        visible: enabled
        acceptedButtons: Qt.RightButton
        onClicked: GlobalStates.openEdit("edges")
    }


    Item {
        id: tabHost
        x: Math.round(barBlock.absX + barBlock.tabX) - barBlock.absX
        y: barBlock.far ? barBlock.barH - Math.round(barBlock.tabH) - Math.round(barBlock.floatGap) : 0
        width: Math.round(barBlock.absX + barBlock.tabX + barBlock.tabW) - Math.round(barBlock.absX + barBlock.tabX)
        height: Math.round(barBlock.tabH) + Math.round(barBlock.floatGap)
        visible: barBlock.tabOpen
        clip: !panelClip.travel

        HoverHandler {
            id: tabHover
            onHoveredChanged: if (!hovered && !blockHover.hovered) barBlock.hoverKind = ""
        }

        Item {
            id: panelClip
            readonly property real areaY: barBlock.far ? 0 : barBlock.barH + Math.round(barBlock.floatGap)
            readonly property real areaH: Math.max(0, tabHost.height - barBlock.barH - Math.round(barBlock.floatGap))
            readonly property bool morphing: barBlock.morphFloat && (barBlock.pouring ? barBlock.pourPose.far < 0.9995 : barBlock.goo < 0.999)
            readonly property bool travel: panelClip.morphing && barBlock.gooFrom !== null
            readonly property var box: {
                if (!panelClip.morphing)
                    return null
                const g = barBlock.gooShape
                const by = barBlock.far ? barBlock.barH - g.y - g.h : g.y
                const l = Math.round(g.x - tabHost.x), r = Math.round(g.x + g.w - tabHost.x)
                const t = Math.round(by - tabHost.y), b = Math.round(by + g.h - tabHost.y)
                if (panelClip.travel)
                    return { x: l, y: t, w: Math.max(0, r - l), h: Math.max(0, b - t) }
                const x0 = Math.max(0, l), x1 = Math.min(tabHost.width, r)
                const y0 = Math.max(panelClip.areaY, t), y1 = Math.min(panelClip.areaY + panelClip.areaH, b)
                return { x: x0, y: y0, w: Math.max(0, x1 - x0), h: Math.max(0, y1 - y0) }
            }
            readonly property real edgeFade: barBlock.growStill ? Math.max(0, Math.min(1, (heroes.span - panelClip.areaH) / 10))
                : panelClip.box && !panelClip.travel ? Math.max(0, Math.min(1, (panelClip.areaH - panelClip.box.h) / 10)) : 0
            readonly property real sideFade: barBlock.growStill ? Math.max(0, Math.min(1, (barBlock.heldW - panelClip.width) / 10)) : 0
            readonly property real morphS: panelClip.box ? panelClip.box.w / Math.max(1, tabHost.width) : 1
            readonly property real areaTop: panelClip.areaY - panelClip.y
            function morphShift(sx, sy) {
                const tx = panelClip.morphS * (sx + panelClip.x) - sx
                const ty = barBlock.far ? panelClip.height - panelClip.morphS * (panelClip.areaTop + panelClip.areaH - sy) - sy
                                        : panelClip.morphS * (sy - panelClip.areaTop) - sy
                return Qt.point(tx, ty)
            }
            x: panelClip.box ? panelClip.box.x : 0
            y: panelClip.box ? panelClip.box.y : panelClip.areaY
            opacity: barBlock.contentT
            width: panelClip.box ? panelClip.box.w : tabHost.width
            height: panelClip.box ? panelClip.box.h : panelClip.areaH
            clip: true
            layer.enabled: (barBlock.tabMoving || panelClip.morphing) && barBlock.panelCorner > 0
            layer.smooth: true
            layer.effect: GE.OpacityMask { maskSource: panelCornerMask }

            Item {
                width: panelClip.width
                height: panelClip.height
                layer.enabled: panelClip.sideFade > 0
                layer.smooth: true
                layer.effect: GE.OpacityMask { maskSource: panelSideMask }

                BarPanelSlot {
                    id: slotA
                    block: barBlock
                    host: tabHost
                    box: panelClip
                    panelSet: panels
                }
                BarPanelSlot {
                    id: slotB
                    block: barBlock
                    host: tabHost
                    box: panelClip
                    panelSet: panels
                }
                BarPanelSlot {
                    id: slotC
                    block: barBlock
                    host: tabHost
                    box: panelClip
                    panelSet: panels
                }
            }

            Loader {
                id: tuckRow
                active: barBlock.tuckOsd
                x: 12
                width: panelClip.width - 24
                y: barBlock.far ? panelClip.height - barBlock.tuckShown + 12
                                : 12 - (barBlock.tuckH - barBlock.tuckShown)
                opacity: barBlock.tuckH > 0 ? Math.max(0, Math.min(1, barBlock.tuckShown / barBlock.tuckH)) : 0
                sourceComponent: panels.tuckOsd
            }
        }

        Rectangle {
            id: panelSideMask
            visible: false
            width: panelClip.width
            height: panelClip.height
            readonly property real feather: Math.min(0.5, 18 / Math.max(1, panelClip.width))
            readonly property color soft: Qt.rgba(1, 1, 1, 1 - panelClip.sideFade)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: panelSideMask.soft }
                GradientStop { position: panelSideMask.feather; color: "white" }
                GradientStop { position: 1 - panelSideMask.feather; color: "white" }
                GradientStop { position: 1; color: panelSideMask.soft }
            }
        }

        Rectangle {
            id: panelCornerMask
            readonly property real r: Math.min(barBlock.panelCorner, width / 2, height / 2)
            visible: false
            width: panelClip.width
            height: panelClip.height
            readonly property real feather: Math.min(0.5, (barBlock.growStill ? 26 : 14) / Math.max(1, panelClip.height))
            readonly property color soft: Qt.rgba(1, 1, 1, 1 - panelClip.edgeFade)
            gradient: Gradient {
                GradientStop { position: 0; color: barBlock.far ? panelCornerMask.soft : "white" }
                GradientStop { position: panelCornerMask.feather; color: "white" }
                GradientStop { position: 1 - panelCornerMask.feather; color: "white" }
                GradientStop { position: 1; color: barBlock.far ? "white" : panelCornerMask.soft }
            }
            topLeftRadius: barBlock.far || barBlock.floating || barBlock.merged ? panelCornerMask.r : 0
            topRightRadius: barBlock.far || barBlock.floating || barBlock.merged ? panelCornerMask.r : 0
            bottomLeftRadius: barBlock.far && !barBlock.floating && !barBlock.merged ? 0 : panelCornerMask.r
            bottomRightRadius: barBlock.far && !barBlock.floating && !barBlock.merged ? 0 : panelCornerMask.r
        }

    }

    readonly property bool resizing: resizer.item ? resizer.item.resizing : false
    readonly property string sizeKind: !barBlock.editing ? ""
        : barBlock.launchHost && GlobalStates.launcherPreview && barBlock.shownKind === "launcher" ? "launcher"
        : barBlock.previewHost && barBlock.shownKind === GlobalStates.panelPreview && !!BarLayout.panelSpecs[barBlock.shownKind]
          && !BarLayout.panelSpecs[barBlock.shownKind].fitOnly
        ? barBlock.shownKind : ""
    readonly property bool sizeHandles: barBlock.sizeKind !== "" && (barBlock.resizing
        || (!tabXAnim.running && !tabWAnim.running && !tabHAnim.running))
    readonly property real tabContentTop: barBlock.far ? barBlock.barH - barBlock.tabH - barBlock.floatGap : barBlock.barH + barBlock.floatGap
    readonly property real tabContentH: Math.max(0, barBlock.tabH - barBlock.barH)
    readonly property bool flushL: Math.abs(barBlock.tabX - (barBlock.spanL - barBlock.absX)) <= 0.5
    readonly property bool flushR: Math.abs(barBlock.tabX + barBlock.tabW - (barBlock.spanR - barBlock.absX)) <= 0.5

    Loader {
        id: resizer
        z: 45
        active: barBlock.sizeKind !== "" || barBlock.resizing
        visible: active
        sourceComponent: BarPanelResize {
            block: barBlock
        }
    }

    BarBlockRow {
        id: itemRow
        block: barBlock
        itemsModel: itemModel
    }

    BarBlockPanels {
        id: panels
        block: barBlock
    }

    HeroFlights {
        id: heroes
        block: barBlock
        box: panelClip
    }

    Shape {
        z: 40
        x: 0
        y: 0
        width: barBlock.width
        height: barBlock.barH
        visible: barBlock.revealT > 0.001 && BarLayout.gapDragT < 0.999
        opacity: barBlock.revealT * (1 - BarLayout.gapDragT)
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeColor: barBlock.blockSelected && BarLayout.gapModel ? "transparent" : Colors.primary
            strokeWidth: barBlock.isDropTarget || barBlock.blockSelected ? 2 : 1.5
            strokeStyle: barBlock.blockSelected ? ShapePath.SolidLine : ShapePath.DashLine
            dashPattern: [3, 3]
            fillColor: Qt.alpha(Colors.primary, barBlock.isDropTarget ? 0.16 : 0.06)

            PathRectangle {
                x: barBlock.bodyX + 2
                y: (barBlock.barH - barBlock.bodyH) / 2 + 3
                width: Math.max(0, barBlock.bodyW - 4)
                height: Math.max(0, barBlock.bodyH - 6)
                radius: Math.max(0, Math.min(14, (barBlock.bodyW - 4) / 2, (barBlock.bodyH - 6) / 2))
            }
        }
    }

    readonly property bool gripShown: editLayer.item ? editLayer.item.gripShown : false

    Loader {
        id: editLayer
        z: 50
        opacity: (1 - BarLayout.gapDragT) * barBlock.bodyFade
        active: barBlock.editMode || barBlock.revealT > 0.001
        sourceComponent: BarBlockEditLayer {
            block: barBlock
        }
    }
}
