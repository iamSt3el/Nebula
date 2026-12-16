import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

CustomListNew {
    id: dd

    property var options: []
    property var current
    property string fallback: ""
    property real minW: 96
    property real maxW: 184
    signal picked(var value)

    function labelOf(o) {
        return o.label ?? String(o.value)
    }

    readonly property real textW: {
        let m = dd.fm.advanceWidth(dd.fallback)
        for (const o of dd.options)
            m = Math.max(m, dd.fm.advanceWidth(dd.labelOf(o)))
        return m
    }
    readonly property FontMetrics fm: FontMetrics {
        font.family: Appearance.fontFamily
        font.pixelSize: Math.round(12 * Appearance.fontScale)
        font.weight: 600
    }

    Layout.preferredWidth: Math.round(Math.max(dd.minW, Math.min(dd.maxW, dd.textW + 62)))
    Layout.preferredHeight: 32
    color: Colors.surfaceContainerHighest
    currentVal: {
        const o = dd.options.find(o => String(o.value) === String(dd.current))
        return o ? dd.labelOf(o) : dd.fallback
    }
    list: dd.options.map(o => ({ name: dd.labelOf(o) }))
    onListChildClicked: child => {
        const o = dd.options.find(o => dd.labelOf(o) === child?.name)
        if (o && String(o.value) !== String(dd.current))
            dd.picked(o.value)
    }
}
