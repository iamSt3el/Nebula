import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host

    mode: "look"
    radius: 28
    implicitWidth: 340
    implicitHeight: lookBody.implicitHeight + 32

    ColumnLayout {
        id: lookBody
        x: 16
        y: 16
        width: pane.implicitWidth - 32
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            EditPill {
                box: 34
                icon: "arrow_back"
                tip: "Back · Esc"
                onClicked: pane.host.pop = ""
            }
            CustomText {
                Layout.fillWidth: true
                content: "Look"
                size: 15
                weight: 600
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            CustomText {
                content: "Card surface"
                size: 13
                weight: 500
                customColor: Colors.primary
            }

            CustomCard {
                autoRadius: false
                M3ButtonGroup {
                    Layout.fillWidth: true
                    fillWidth: true
                    model: [
                        { value: "flat",    label: "Solid", icon: "square" },
                        { value: "frosted", label: "Frost", icon: "blur_on" }
                    ]
                    activeCheck: function(v) { return WidgetSizes.cardStyle === v }
                    onSegmentClicked: function(v) {
                        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, { cardStyle: v })
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: WidgetSizes.cardStyle !== "flat"

            CustomText {
                content: "Card opacity"
                size: 13
                weight: 500
                customColor: Colors.primary
            }

            CustomCard {
                autoRadius: false
                M3Slider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    stepCount: 5
                    stepLabels: ["clear", "frosted", "hazy", "light", "solid"]
                    currentStep: {
                        const vals = [0.30, 0.45, 0.60, 0.75, 0.90]
                        const cur = SettingsConfig.widgets.cardOpacity ?? 0.60
                        let best = 0
                        for (let i = 1; i < vals.length; i++)
                            if (Math.abs(vals[i] - cur) < Math.abs(vals[best] - cur)) best = i
                        return best
                    }
                    onStepChanged: step => {
                        const vals = [0.30, 0.45, 0.60, 0.75, 0.90]
                        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, { cardOpacity: vals[step] })
                    }
                }
            }
        }
    }
}
