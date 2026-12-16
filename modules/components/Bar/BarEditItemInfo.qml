import QtQuick

QtObject {
    id: info

    property string sel: ""
    property var panel: null

    readonly property var entry: info.sel !== "" && info.sel.indexOf("dash:") !== 0 ? BarLayout.entry(info.sel) : null
    readonly property var styleSpec: info.entry && info.entry.options
        ? info.entry.options.find(o => o.key === "style" && (o.type === "grid" || o.type === "choice") && o.choices) ?? null : null
    readonly property var styleValue: info.styleSpec ? BarLayout.opt(info.sel, "style") : undefined
    readonly property string styleLabel: {
        if (!info.styleSpec)
            return ""
        const c = info.styleSpec.choices.find(x => x.value === info.styleValue)
        return c ? c.label : ""
    }
    readonly property string tint: info.sel !== "" ? BarLayout.itemStyle(info.sel, "tint", "none") : "none"
    readonly property var colorSpec: {
        const opts = info.entry && info.entry.options ? info.entry.options : []
        const c = opts.find(o => o.key === "color" && o.type === "choice")
        if (!c)
            return null
        if (c.onlyIf && c.onlyIf.values.indexOf(BarLayout.opt(info.sel, c.onlyIf.key)) < 0)
            return null
        return c
    }
    readonly property string colorValue: info.colorSpec ? String(BarLayout.opt(info.sel, "color")) : ""
    readonly property bool placed: info.sel !== "" && BarLayout.isPlaced(info.sel)
}
