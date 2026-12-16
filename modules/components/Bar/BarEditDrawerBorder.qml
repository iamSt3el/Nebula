import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditPage {
    id: borderPage
    required property Item host

    name: "border"
    title: "Screen border"

    Repeater {
        model: [
            { key: "size",   label: "Thickness", icon: "line_weight",    min: 2, max: 32, step: 2 },
            { key: "radius", label: "Corners",   icon: "rounded_corner", min: 0, max: 40, step: 2 }
        ]

        EditListRow {
            id: sizeRow
            required property var modelData
            readonly property real cur: Number(BarLayout.screenBorder[sizeRow.modelData.key])
            icon: sizeRow.modelData.icon
            label: sizeRow.modelData.label

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: sizeRow.cur
                from: sizeRow.modelData.min
                to: sizeRow.modelData.max
                stepSize: sizeRow.modelData.step
                onPicked: v => BarLayout.setBorder({ [sizeRow.modelData.key]: v })
            }
        }
    }

    EditListRow {
        section: true
        label: "Sides"
    }

    Repeater {
        model: [
            { value: "top",    label: "Top",    icon: "border_top" },
            { value: "bottom", label: "Bottom", icon: "border_bottom" },
            { value: "left",   label: "Left",   icon: "border_left" },
            { value: "right",  label: "Right",  icon: "border_right" }
        ]

        EditListRow {
            id: sideRow
            required property var modelData
            readonly property bool on: BarLayout.screenBorder[sideRow.modelData.value] !== false
            icon: sideRow.modelData.icon
            label: sideRow.modelData.label
            clickable: true
            onClicked: BarLayout.setBorder({ [sideRow.modelData.value]: !sideRow.on })

            CustomToogle {
                isToggleOn: sideRow.on
                onToggled: state => BarLayout.setBorder({ [sideRow.modelData.value]: state })
            }
        }
    }
}
