import QtQuick

QtObject {
    id: info

    property string block: ""

    readonly property bool valid: info.block !== ""
    readonly property string name: info.valid ? BarLayout.blockName(info.block) : ""
    readonly property var blockData: info.valid ? BarLayout.blockById(info.block) : null
    readonly property string side: info.blockData ? info.blockData.edge : "top"
    readonly property string shape: info.valid ? BarLayout.blockShape(info.block) : ""
    readonly property string tint: info.valid ? BarLayout.blockStyle(info.block, "tint", "none") : "none"
    readonly property bool split: info.valid && BarLayout.splitBlock(info.block)
    readonly property real opacityPct: info.valid ? BarLayout.blockStyle(info.block, "opacity", 100) : 100
    readonly property bool fadable: info.shape === "pill" && !info.split
    readonly property string panels: info.blockData ? BarLayout.panelStyleFor(info.block, info.blockData.edge, info.shape) : ""
    readonly property bool hasPanelGap: info.panels === "floating" || info.panels === "merged"

    readonly property var gaps: info.valid ? BarLayout.blockGaps(info.block, info.side) : null
    readonly property var ownEdgeGap: BarLayout.blockStyle(info.block, "edgeGap", null)
    readonly property bool ownLift: typeof info.ownEdgeGap === "number"
    readonly property real lift: info.gaps ? Math.max(0, info.gaps.edge) : 0
    readonly property real barEdgeGap: BarLayout.edgeGaps(info.side).edge
    readonly property real edgeNow: info.gaps ? info.gaps.edge : 0
    readonly property string position: !info.ownLift ? "follow" : info.ownEdgeGap <= 0.5 ? "edge" : "lift"

    readonly property bool hasPrev: {
        const b = info.blockData
        if (!b)
            return false
        const group = BarLayout.allBlocks.filter(o => o.id !== "__sys" && o.edge === b.edge && o.anchor === b.anchor)
        return group.findIndex(o => o.id === b.id) > 0
    }
    readonly property var ownGap: BarLayout.blockStyle(info.block, "gapBefore", null)
    readonly property bool hasOwnGap: typeof info.ownGap === "number" && info.ownGap >= 0
    readonly property real gapNow: info.gaps && info.gaps.gapBefore >= 0 ? info.gaps.gapBefore : BarLayout.edgeGaps(info.side).block

    readonly property var ownHeight: BarLayout.blockStyle(info.block, "height", null)
    readonly property bool hasOwnHeight: typeof info.ownHeight === "number" && info.ownHeight > 0
    readonly property real edgeHeight: Number(BarLayout.edge(info.side).height ?? 40)
    readonly property real heightNow: info.hasOwnHeight ? info.ownHeight : info.edgeHeight
    readonly property bool pillShape: info.valid && BarLayout.blockShape(info.block, info.side) === "pill"

    readonly property real full: info.blockData ? BarLayout.edge(info.blockData.edge).height / 2 : 20
    readonly property var ownRadius: BarLayout.blockStyle(info.block, "radius", null)
    readonly property bool hasRadius: typeof info.ownRadius === "number" && info.ownRadius >= 0
    readonly property string corner: !info.hasRadius ? "follow" : info.ownRadius <= 0.5 ? "square"
        : info.ownRadius >= info.full - 0.5 ? "round" : "soft"
    readonly property real radiusNow: {
        if (info.hasRadius)
            return Math.min(info.ownRadius, info.full)
        const r = info.gaps ? info.gaps.radius : -1
        return r < 0 ? info.full : Math.min(r, info.full)
    }
    readonly property var corners: info.valid ? BarLayout.blockCorners(info.block) : ({ tl: null, tr: null, br: null, bl: null })
    readonly property bool customCorners: ["tl", "tr", "br", "bl"].some(k => info.corners[k] !== null)

    function setCorner(v) {
        BarLayout.setBlockStyle(info.block, "radius", v === "follow" ? undefined
            : v === "square" ? 0 : v === "round" ? Math.floor(info.full) : Math.round(info.full / 2))
    }

    function cornerValue(k) {
        const v = info.corners[k]
        return v === null ? info.radiusNow : Math.min(v, info.full)
    }

    function pickPosition(v) {
        BarLayout.setBlockStyle(info.block, "edgeGap", v === "follow" ? undefined
            : v === "edge" ? 0 : Math.max(0, info.barEdgeGap) + 10)
        BarLayout.flashGap("edges", info.side, info.block)
    }

    function nudgeLift(d) {
        BarLayout.setBlockStyle(info.block, "edgeGap", Math.max(0, Math.min(60, Math.round(info.edgeNow) + d)))
        BarLayout.flashGap("edges", info.side, info.block)
    }
}
