import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditPage {
    id: lookPage
    required property Item host

    name: "look"
    title: "Look"
    canReset: BarLayout.itemLookChanged(host.selected)
    onReset: BarLayout.resetItemLook(host.selected)

    EditListRow {
        visible: !host.chromeless
        icon: "format_color_fill"
        label: "Tint"

        EditDropdown {
            options: host.tintChoices
            current: host.itemTint
            onPicked: v => BarLayout.setItemStyle(host.selected, "tint", v)
        }
    }

    EditListRow {
        visible: host.iconSizable
        icon: "photo_size_select_small"
        label: "Icon size"

        EditStepper {
            boxWidth: 116
            boxColor: Colors.surfaceContainerHighest
            value: host.itemIconSize > 0 ? Math.round(host.itemIconSize) : 10
            from: 10
            to: 24
            stepSize: 1
            canAuto: true
            autoBelow: true
            isAuto: !(host.itemIconSize > 0)
            onPicked: v => BarLayout.setItemStyle(host.selected, "iconSize", v)
            onAutoPicked: BarLayout.setItemStyle(host.selected, "iconSize", 0)
        }
    }

    EditListRow {
        visible: !host.chromeless && host.chipStyled && !host.ownShape && host.iconItem
        icon: "interests"
        label: "Shape"
        value: host.shapeName(host.itemShape)
        nav: true
        onClicked: host.openPage("itemshape", null)
    }

    EditListRow {
        visible: host.rotatable
        icon: "rotate_right"
        label: "Rotate"

        EditStepper {
            readonly property real angle: BarLayout.itemStyle(host.selected, "rotate", 0)
            boxWidth: 116
            boxColor: Colors.surfaceContainerHighest
            value: angle
            from: 0
            to: 345
            stepSize: 15
            unit: "°"
            onPicked: v => {
                if (v !== angle)
                    BarLayout.setItemStyle(host.selected, "rotate", v)
            }
        }
    }

    EditListRow {
        section: true
        visible: chipRepeater.count > 0 && !host.chromeless && (host.chipStyled || host.groupPage)
        label: "Chip"
    }

    Repeater {
        id: chipRepeater
        model: [
            { key: "radius", label: "Corners",   icon: "rounded_corner",   min: 0, max: 24,  step: 1, def: -1, auto: "Pill", shapeLabel: "",        tintOnly: true,  groupOnly: false },
            { key: "pad",    label: "Padding",   icon: "padding",          min: 0, max: 24,  step: 2, def: 10, auto: "",     shapeLabel: "Padding", tintOnly: true,  groupOnly: false },
            { key: "gap",    label: "Spacing",   icon: "space_bar",        min: 0, max: 20,  step: 2, def: -1, auto: "Auto", shapeLabel: "Spacing", tintOnly: false, groupOnly: true },
            { key: "minW",   label: "Min width", icon: "width",            min: 0, max: 160, step: 8, def: 0,  auto: "",     shapeLabel: "",        tintOnly: true,  groupOnly: false },
            { key: "minH",   label: "Height",    icon: "height",           min: 0, max: 56,  step: 2, def: 0,  auto: "",     shapeLabel: "Size",    tintOnly: false, groupOnly: false }
        ]

        EditListRow {
            id: chipRow
            required property var modelData
            readonly property bool hasAuto: chipRow.modelData.auto !== ""
            readonly property real cur: BarLayout.itemStyle(host.selected, chipRow.modelData.key, chipRow.modelData.def)
            readonly property bool isAuto: chipRow.hasAuto && chipRow.cur < 0

            visible: !host.chromeless
                && (host.chipStyled || (!chipRow.modelData.tintOnly && host.groupPage))
                && (!chipRow.modelData.groupOnly || host.groupPage)
                && (!host.shapedChip || chipRow.modelData.shapeLabel !== "")
            icon: chipRow.modelData.icon
            label: host.shapedChip && chipRow.modelData.shapeLabel !== "" ? chipRow.modelData.shapeLabel : chipRow.modelData.label

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: chipRow.isAuto ? chipRow.modelData.min : chipRow.cur
                from: chipRow.modelData.min
                to: chipRow.modelData.max
                stepSize: chipRow.modelData.step
                canAuto: chipRow.hasAuto
                autoBelow: true
                isAuto: chipRow.isAuto
                autoText: chipRow.hasAuto ? chipRow.modelData.auto : "Auto"
                onPicked: v => {
                    if (v !== chipRow.cur)
                        BarLayout.setItemStyle(host.selected, chipRow.modelData.key, v)
                }
                onAutoPicked: BarLayout.setItemStyle(host.selected, chipRow.modelData.key, -1)
            }
        }
    }
}
