import QtQuick
import QtQuick.Layouts
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    required property QtObject info

    mode: "tint"
    radius: 28
    implicitWidth: tintRow.implicitWidth + 24
    implicitHeight: 56

    RowLayout {
        id: tintRow
        anchors.centerIn: parent
        spacing: 12

        EditKit.Pill {
            icon: "arrow_back"
            box: 36
            tip: "Back · Esc"
            onClicked: pane.host.pop = ""
        }

        BarEditTintDots {
            current: pane.info.tint
            choices: pane.host.tints
            onPicked: v => BarLayout.setBlockStyle(pane.host.selBlock, "tint", v)
        }

        EditStepper {
            visible: pane.info.fadable
            value: pane.info.opacityPct
            from: 0
            to: 100
            stepSize: 10
            unit: "%"
            onPicked: v => BarLayout.setBlockStyle(pane.host.selBlock, "opacity", v >= 100 ? undefined : v)
        }
    }
}
