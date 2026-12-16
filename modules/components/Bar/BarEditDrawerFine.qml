import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditPage {
    id: finePage
    required property Item host

    readonly property int ownCorners: {
        const ids = BarLayout.edgeOverrides(host.edgeSide, "corners").map(b => b.id)
        for (const b of BarLayout.edgeOverrides(host.edgeSide, "radius"))
            if (ids.indexOf(b.id) < 0)
                ids.push(b.id)
        return ids.length
    }

    name: "fine"
    title: "Fine-tune spacing"

    Repeater {
        model: [
            { key: "edge",   label: "From the screen edge", icon: "border_outer",      min: -60, max: 40,  step: 1 },
            { key: "block",  label: "Between blocks",       icon: "view_column",       min: 0,   max: 60,  step: 1 },
            { key: "end",    label: "At the ends",          icon: "keyboard_tab",      min: 0,   max: 120, step: 2 },
            { key: "fill",   label: "Fill between groups",  icon: "format_color_fill", min: 0,   max: 100, step: 5, scale: 100, unit: "%" },
            { key: "radius", label: "Corners",              icon: "rounded_corner",    min: 0,   max: 28,  step: 1, auto: -1 },
            { key: "slant",  label: "Slant",                icon: "format_italic",     min: 0,   max: 30,  step: 1, unit: "°" }
        ]

        EditListRow {
            id: gapRow
            required property var modelData
            readonly property real scale: gapRow.modelData.scale ?? 1
            readonly property real cur: Number(BarLayout.edgeGaps(host.edgeSide)[gapRow.modelData.key] ?? 0) * gapRow.scale
            readonly property bool hasAuto: gapRow.modelData.auto !== undefined
            readonly property bool isAuto: gapRow.hasAuto && gapRow.cur < 0

            icon: gapRow.modelData.icon
            label: gapRow.modelData.label
            onHoveredChanged: BarLayout.hoverGap(hovered, "edges", host.edgeSide, "")

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: gapRow.isAuto ? gapRow.modelData.min : Math.max(gapRow.modelData.min, gapRow.cur)
                from: gapRow.modelData.min
                to: gapRow.modelData.max
                stepSize: gapRow.modelData.step
                unit: gapRow.modelData.unit ?? "px"
                canAuto: gapRow.hasAuto
                autoBelow: true
                isAuto: gapRow.isAuto
                autoText: "Auto"
                onPicked: v => BarLayout.setEdgeGaps(host.edgeSide, { [gapRow.modelData.key]: v / gapRow.scale })
                onAutoPicked: BarLayout.setEdgeGaps(host.edgeSide, { [gapRow.modelData.key]: gapRow.modelData.auto })
            }
        }
    }

    Item {
        visible: finePage.ownCorners > 0
        implicitHeight: 8
    }

    EditListRow {
        visible: finePage.ownCorners > 0
        icon: "info"
        label: finePage.ownCorners + (finePage.ownCorners === 1 ? " block keeps its own corners" : " blocks keep their own corners")

        M3Button {
            size: "xsmall"
            variant: "text"
            icon: "sync"
            label: "Make all follow"
            onClicked: {
                BarLayout.clearEdgeOverrides(host.edgeSide, "corners")
                BarLayout.clearEdgeOverrides(host.edgeSide, "radius")
            }
        }
    }
}
