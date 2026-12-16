import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditPage {
    id: shadowPage
    required property Item host

    name: "shadow"
    title: "Shadow style"

    EditListRow {
        icon: "blur_on"
        label: "Style"

        EditDropdown {
            options: BarLayout.shadowPresets
            current: BarLayout.shadowPreset
            fallback: "Custom"
            onPicked: v => BarLayout.applyShadowPreset(v)
        }
    }
    EditListRow {
        icon: "colors"
        label: "Colour"

        EditDropdown {
            options: [{ value: false, label: "Black" }, { value: true, label: "Theme tint" }]
            current: BarLayout.barShadow.tint === true
            onPicked: v => BarLayout.setShadow({ tint: v })
        }
    }

    EditListRow {
        section: true
        label: "Adjust"
    }

    Repeater {
        model: [
            { key: "size",     label: "Size",     icon: "blur_circular",  min: 4, max: 48,  step: 2, unit: "px" },
            { key: "strength", label: "Strength", icon: "contrast",       min: 0, max: 100, step: 5, unit: "%" },
            { key: "offset",   label: "Offset",   icon: "south",          min: 0, max: 16,  step: 1, unit: "px" },
            { key: "contact",  label: "Contact",  icon: "vertical_align_bottom", min: 0, max: 100, step: 5, unit: "%" }
        ]

        EditListRow {
            id: shRow
            required property var modelData
            readonly property real cur: Number(BarLayout.barShadow[shRow.modelData.key])
            icon: shRow.modelData.icon
            label: shRow.modelData.label

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: shRow.cur
                from: shRow.modelData.min
                to: shRow.modelData.max
                stepSize: shRow.modelData.step
                unit: shRow.modelData.unit
                onPicked: v => BarLayout.setShadow({ [shRow.modelData.key]: v })
            }
        }
    }
}
