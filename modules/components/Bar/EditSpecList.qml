pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

ColumnLayout {
    id: list

    property string instanceId: ""
    property var specs: []
    property string section: ""
    property int foldAt: 4
    property var getter: function(key) { return BarLayout.opt(list.instanceId, key) }
    property var setter: function(key, v) { BarLayout.setOption(list.instanceId, key, v) }
    signal openSection(var heading)
    signal openSpec(var spec)

    readonly property var headOf: {
        const out = []
        let h = ""
        for (const s of list.specs) {
            if (s.type === "heading")
                h = s.key
            out.push(h)
        }
        return out
    }
    readonly property var folded: {
        const n = {}
        list.specs.forEach((s, i) => {
            const h = list.headOf[i]
            if (s.type !== "heading" && h !== "")
                n[h] = (n[h] ?? 0) + 1
        })
        const f = {}
        for (const k in n)
            f[k] = n[k] >= list.foldAt
        return f
    }

    function cleanLabel(t) {
        return String(t ?? "").replace(/\s{2,}.*$/, "")
    }

    function shownSpec(s) {
        const c = s.onlyIf ?? null
        return !c || c.values.indexOf(list.getter(c.key)) >= 0
    }

    function summary(headKey) {
        const rows = list.specs.filter((s, i) => list.headOf[i] === headKey && s.type !== "heading" && list.shownSpec(s))
        if (rows.length > 0 && rows.every(s => s.type === "toggle")) {
            const on = rows.filter(s => list.getter(s.key) === true)
            if (on.length === 0)
                return "All off"
            if (on.length === rows.length)
                return "All on"
            if (on.length > 2)
                return on.length + " of " + rows.length + " on"
            return on.map(s => list.cleanLabel(s.label)).join(", ")
        }
        return rows.length === 1 ? "1 setting" : rows.length + " settings"
    }

    Layout.fillWidth: true
    spacing: 2

    Repeater {
        model: list.specs

        EditSpecRow {
            required property var modelData
            required property int index
            readonly property string head: list.headOf[index] ?? ""
            owner: list
            spec: modelData
            inList: list.section === ""
                ? (modelData.type === "heading" || head === "" || !list.folded[head])
                : (modelData.type !== "heading" && head === list.section)
        }
    }
}
