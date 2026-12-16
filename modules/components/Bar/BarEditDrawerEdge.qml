import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

ColumnLayout {
    id: edgesPage
    required property Item host

    readonly property bool upright: host.edgeSide === "left" || host.edgeSide === "right"
    readonly property bool custom: BarLayout.gapPresetOf(host.edgeSide) === ""

    Layout.fillWidth: true
    spacing: 10
    visible: !host.itemPage && host.tab !== "general"

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        visible: host.edgeBlocks.length > 0

        EditListRow {
            icon: "visibility"
            label: "Show this edge"
            sub: host.edgeCfg.hidden ? "Hidden. Its blocks stay saved." : ""
            clickable: true
            onClicked: BarLayout.setEdge(host.edgeSide, "hidden", !host.edgeCfg.hidden)

            CustomToogle {
                isToggleOn: !host.edgeCfg.hidden
                onToggled: state => BarLayout.setEdge(host.edgeSide, "hidden", !state)
            }
        }
        EditListRow {
            visible: !host.edgeCfg.hidden
            icon: "unfold_less"
            label: "Auto-hide"
            clickable: true
            onClicked: BarLayout.setEdge(host.edgeSide, "autoHide", !host.edgeCfg.autoHide)

            CustomToogle {
                isToggleOn: host.edgeCfg.autoHide
                onToggled: state => BarLayout.setEdge(host.edgeSide, "autoHide", state)
            }
        }
        EditListRow {
            visible: !host.edgeCfg.hidden
            icon: "sports_esports"
            label: "Hide in game mode"
            clickable: true
            onClicked: BarLayout.setEdge(host.edgeSide, "gameHide", host.edgeCfg.gameHide !== true)

            CustomToogle {
                isToggleOn: host.edgeCfg.gameHide === true
                onToggled: state => BarLayout.setEdge(host.edgeSide, "gameHide", state)
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            icon: "view_column"
            label: "Block shape"

            EditDropdown {
                options: BarLayout.gapPresetInfo
                current: BarLayout.gapPresetOf(host.edgeSide)
                fallback: "Custom"
                onPicked: v => BarLayout.applyGapPreset(host.edgeSide, v)
            }
        }
        EditListRow {
            icon: "tune"
            label: "Fine-tune spacing"
            value: edgesPage.custom ? "Your own mix" : ""
            nav: true
            onClicked: host.openPage("fine", null)
        }
        EditListRow {
            icon: "height"
            label: "Thickness"
            onHoveredChanged: BarLayout.hoverGap(hovered, "height", host.edgeSide, "")

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: Number(host.edgeCfg.height)
                from: 28
                to: 80
                stepSize: 2
                onPicked: v => {
                    if (v !== Number(host.edgeCfg.height))
                        BarLayout.setEdge(host.edgeSide, "height", v)
                    BarLayout.flashGap("height", host.edgeSide, "")
                }
            }
        }
        EditListRow {
            icon: "photo_size_select_small"
            label: "Icon size"
            onHoveredChanged: BarLayout.hoverGap(hovered, "iconSize", host.edgeSide, "")

            EditStepper {
                readonly property real cur: Number(host.edgeCfg.iconSize)
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: cur > 0 ? cur : 16
                from: 16
                to: 48
                stepSize: 2
                canAuto: true
                autoBelow: true
                isAuto: !(cur > 0)
                onPicked: v => {
                    if (v !== cur)
                        BarLayout.setEdge(host.edgeSide, "iconSize", v)
                    BarLayout.flashGap("iconSize", host.edgeSide, "")
                }
                onAutoPicked: {
                    BarLayout.setEdge(host.edgeSide, "iconSize", 0)
                    BarLayout.flashGap("iconSize", host.edgeSide, "")
                }
            }
        }
        EditListRow {
            icon: "space_bar"
            label: "Item gap"
            onHoveredChanged: BarLayout.hoverGap(hovered, "itemGap", host.edgeSide, "")

            EditStepper {
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: Number(host.edgeCfg.itemGap)
                from: 0
                to: 16
                stepSize: 1
                onPicked: v => {
                    if (v !== Number(host.edgeCfg.itemGap))
                        BarLayout.setEdge(host.edgeSide, "itemGap", v)
                    BarLayout.flashGap("itemGap", host.edgeSide, "")
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            section: true
            label: "Panels"
        }
        EditListRow {
            icon: "web_asset"
            label: "Panel style"

            EditDropdown {
                options: BarLayout.panelStyleInfo
                current: host.edgePanels
                fallback: "Mixed"
                onPicked: v => BarLayout.setEdgePanels(host.edgeSide, v)
            }
        }
        EditListRow {
            icon: "animation"
            label: "Panel motion"
            sub: "All edges"

            EditDropdown {
                options: [{ value: "default", label: "Grow" }, { value: "shared", label: "Shared elements" }]
                current: SettingsConfig.general.panelMorph ?? "default"
                onPicked: v => SettingsConfig.general = Object.assign({}, SettingsConfig.general, { panelMorph: v })
            }
        }
        EditListRow {
            icon: "vertical_align_center"
            label: "Panel gap"
            onHoveredChanged: BarLayout.hoverGap(hovered, "panelGap", "", "")

            EditStepper {
                readonly property bool own: typeof host.edgeCfg.panelGap === "number" && host.edgeCfg.panelGap >= 0
                boxWidth: 116
                boxColor: Colors.surfaceContainerHighest
                value: own ? BarLayout.edgePanelGap(host.edgeSide) : 0
                from: 0
                to: 40
                stepSize: 2
                canAuto: true
                autoBelow: true
                isAuto: !own
                autoText: "Bar · " + Math.round(BarLayout.panelGap)
                onPicked: v => {
                    if (!own || v !== BarLayout.edgePanelGap(host.edgeSide))
                        BarLayout.setEdgePanelGap(host.edgeSide, v)
                    BarLayout.flashGap("panelGap", "", "")
                }
                onAutoPicked: {
                    BarLayout.setEdgePanelGap(host.edgeSide, null)
                    BarLayout.flashGap("panelGap", "", "")
                }
            }
        }
        EditListRow {
            visible: host.panelOverrides > 0 || host.gapOverrides > 0
            icon: "call_split"
            label: {
                const n = Math.max(host.panelOverrides, host.gapOverrides)
                return n === 1 ? "1 block has its own panels" : n + " blocks have their own panels"
            }

            M3Button {
                size: "xsmall"
                variant: "text"
                icon: "sync"
                label: "Match edge"
                onClicked: {
                    BarLayout.clearEdgeOverrides(host.edgeSide, "panels")
                    BarLayout.clearEdgeOverrides(host.edgeSide, "panelGap")
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        EditListRow {
            icon: "add_box"
            label: "Add a block"

            Repeater {
                model: edgesPage.upright
                    ? [{ value: "left", icon: "align_vertical_top", tip: "At the top" },
                       { value: "center", icon: "align_vertical_center", tip: "In the middle" },
                       { value: "right", icon: "align_vertical_bottom", tip: "At the bottom" }]
                    : [{ value: "left", icon: "align_horizontal_left", tip: "On the left" },
                       { value: "center", icon: "align_horizontal_center", tip: "In the centre" },
                       { value: "right", icon: "align_horizontal_right", tip: "On the right" }]

                EditPill {
                    required property var modelData
                    box: 34
                    tonal: true
                    icon: modelData.icon
                    tip: modelData.tip
                    onClicked: BarLayout.addBlock(modelData.value, host.edgeSide)
                }
            }
        }
    }
}
