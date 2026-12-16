import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

ColumnLayout {
    id: generalPage
    required property Item host

    readonly property int sideCount: ["top", "bottom", "left", "right"].filter(s => BarLayout.screenBorder[s] !== false).length
    readonly property string shadowName: {
        const p = BarLayout.shadowPresets.find(q => q.value === BarLayout.shadowPreset)
        return (p ? p.label : "Custom") + (BarLayout.barShadow.tint === true ? " · tinted" : "")
    }

    Layout.fillWidth: true
    spacing: 10
    visible: !host.itemPage && host.tab === "general"

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            icon: "crop_free"
            label: "Screen border"
            clickable: true
            onClicked: BarLayout.setBorder({ on: BarLayout.screenBorder.on !== true })

            CustomToogle {
                isToggleOn: BarLayout.screenBorder.on === true
                onToggled: state => BarLayout.setBorder({ on: state })
            }
        }
        EditListRow {
            visible: BarLayout.screenBorder.on === true
            icon: "border_style"
            label: "Size and sides"
            value: Math.round(Number(BarLayout.screenBorder.size)) + " px · " + (generalPage.sideCount === 4 ? "all sides" : generalPage.sideCount + " sides")
            nav: true
            onClicked: host.openPage("border", null)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            icon: "shadow"
            label: "Shadow under the bar"
            clickable: true
            onClicked: BarLayout.setShadow({ on: BarLayout.barShadow.on !== true })

            CustomToogle {
                isToggleOn: BarLayout.barShadow.on === true
                onToggled: state => BarLayout.setShadow({ on: state })
            }
        }
        EditListRow {
            visible: BarLayout.barShadow.on === true
            icon: "blur_on"
            label: "Shadow style"
            value: generalPage.shadowName
            nav: true
            onClicked: host.openPage("shadow", null)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            icon: "vertical_align_center"
            label: "Panel gap"
            sub: "Resets every edge and block to this gap"
            onHoveredChanged: BarLayout.hoverGap(hovered, "panelGap", "", "")

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: BarLayout.panelGap
                from: 0
                to: 40
                stepSize: 2
                onPicked: v => {
                    if (v !== BarLayout.panelGap)
                        BarLayout.setPanelGap(v)
                    BarLayout.flashGap("panelGap", "", "")
                }
            }
        }
        EditListRow {
            icon: "push_pin"
            label: "Pinned apps"
            value: ServiceApps.pinnedApps.length === 1 ? "1 app" : ServiceApps.pinnedApps.length + " apps"
            nav: true
            onClicked: host.openPage("pins", null)
        }
    }
}
