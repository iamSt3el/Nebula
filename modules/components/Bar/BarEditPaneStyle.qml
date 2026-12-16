import QtQuick
import QtQuick.Layouts
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    required property QtObject info

    mode: "style"
    radius: 26
    implicitWidth: 380
    implicitHeight: col.implicitHeight + 24

    ColumnLayout {
        id: col
        x: 12
        y: 12
        width: pane.implicitWidth - 24
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            EditKit.Pill {
                icon: "arrow_back"
                box: 34
                tip: "Back · Esc"
                onClicked: pane.host.pop = ""
            }
            CustomText {
                Layout.fillWidth: true
                content: pane.info.entry ? pane.info.entry.label + " style" : "Style"
                size: 14
                weight: 600
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: pane.info.styleSpec ? pane.info.styleSpec.choices : []

                EditKit.ChoiceChip {
                    required property var modelData
                    label: modelData.label
                    icon: modelData.icon ?? ""
                    lit: pane.info.styleValue === modelData.value
                    onClicked: BarLayout.setOption(pane.host.sel, "style", modelData.value)
                }
            }
        }
    }
}
