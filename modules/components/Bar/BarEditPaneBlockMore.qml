import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    required property QtObject info
    readonly property string blk: pane.host.selBlock

    mode: "blockMore"
    radius: 28
    implicitWidth: 420
    implicitHeight: blockCol.implicitHeight + 32

    ColumnLayout {
        id: blockCol
        x: 16
        y: 16
        width: pane.implicitWidth - 32
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            EditKit.Pill {
                icon: "arrow_back"
                box: 34
                tip: "Back · Esc"
                onClicked: pane.host.pop = ""
            }
            CustomText {
                Layout.fillWidth: true
                content: pane.info.name
                size: 15
                weight: 600
            }
            EditKit.Pill {
                icon: "sync"
                label: "Match the edge"
                box: 34
                usable: pane.blk !== "" && BarLayout.blockHasOwnStyle(pane.blk)
                tip: "Use the edge's spacing, corners and panel style again"
                onClicked: BarLayout.matchEdge(pane.blk)
            }
        }

        EditKit.SectionLabel { content: "Spacing" }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            HoverHandler {
                onHoveredChanged: BarLayout.hoverGap(hovered, "edges", pane.info.side, pane.blk)
            }
            CustomText {
                Layout.preferredWidth: 120
                content: "Lift off the edge"
                size: 12
            }
            EditStepper {
                Layout.fillWidth: true
                value: Math.round(pane.info.lift)
                from: 0
                to: 60
                stepSize: 1
                canAuto: true
                isAuto: !pane.info.ownLift
                autoLabel: "Like the edge"
                autoText: Math.round(pane.info.lift) + " px"
                offValue: Math.round(pane.info.lift)
                onPicked: v => {
                    BarLayout.setBlockStyle(pane.blk, "edgeGap", v)
                    BarLayout.flashGap("edges", pane.info.side, pane.blk)
                }
                onAutoPicked: BarLayout.setBlockStyle(pane.blk, "edgeGap", undefined)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: pane.info.pillShape
            spacing: 12
            CustomText {
                Layout.preferredWidth: 120
                content: "Height"
                size: 12
            }
            EditStepper {
                Layout.fillWidth: true
                value: Math.round(pane.info.heightNow)
                from: 20
                to: 96
                stepSize: 2
                canAuto: true
                isAuto: !pane.info.hasOwnHeight
                autoLabel: "Like the edge"
                autoText: Math.round(pane.info.edgeHeight) + " px"
                offValue: Math.round(pane.info.edgeHeight)
                onPicked: v => BarLayout.setBlockStyle(pane.blk, "height", v)
                onAutoPicked: BarLayout.setBlockStyle(pane.blk, "height", undefined)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: pane.info.hasPrev
            spacing: 12
            CustomText {
                Layout.preferredWidth: 120
                content: "Space before it"
                size: 12
            }
            EditStepper {
                Layout.fillWidth: true
                value: Math.round(pane.info.gapNow)
                from: 0
                to: 60
                stepSize: 1
                canAuto: true
                isAuto: !pane.info.hasOwnGap
                autoLabel: "Like the edge"
                autoText: Math.round(pane.info.gapNow) + " px"
                offValue: Math.round(pane.info.gapNow)
                onPicked: v => BarLayout.setBlockStyle(pane.blk, "gapBefore", v)
                onAutoPicked: BarLayout.setBlockStyle(pane.blk, "gapBefore", undefined)
            }
        }

        EditKit.SectionLabel {
            visible: !pane.info.split
            content: "Corners"
        }

        EditChoice {
            Layout.fillWidth: true
            visible: !pane.info.split
            maxPerRow: 4
            minCell: 70
            rowHeight: 34
            choices: [
                { value: "follow", label: "Like the edge" },
                { value: "square", label: "Square" },
                { value: "soft", label: "Soft" },
                { value: "round", label: "Round" }
            ]
            value: pane.info.corner
            onPicked: v => pane.info.setCorner(v)
        }
        EditSideRow {
            visible: !pane.info.split
            icon: "rounded_corner"
            label: "Each corner"
            value: pane.info.customCorners ? "Set one by one" : ""
            lit: pane.info.customCorners
            onClicked: pane.host.pop = "corners"
        }

        EditKit.SectionLabel { content: "Colour" }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            BarEditTintDots {
                current: pane.info.tint
                choices: pane.host.tints
                onPicked: v => BarLayout.setBlockStyle(pane.blk, "tint", v)
            }
            Item { Layout.fillWidth: true }
            CustomText {
                visible: pane.info.shape === "pill"
                content: "Split into shapes"
                size: 12
            }
            CustomToogle {
                visible: pane.info.shape === "pill"
                isToggleOn: pane.info.split
                onToggled: state => BarLayout.setBlockSplit(pane.blk, state)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: pane.info.fadable
            spacing: 10
            CustomText {
                Layout.fillWidth: true
                content: "Opacity"
                size: 12
            }
            EditStepper {
                value: pane.info.opacityPct
                from: 0
                to: 100
                stepSize: 10
                unit: "%"
                onPicked: v => BarLayout.setBlockStyle(pane.blk, "opacity", v >= 100 ? undefined : v)
            }
        }

        EditKit.SectionLabel { content: "Panels open" }

        EditTextChoice {
            id: panelsChoice
            readonly property bool own: BarLayout.ownPanels(pane.blk) !== ""
            Layout.fillWidth: true
            cols: 2
            model: [{
                value: "follow",
                label: "Like the edge",
                desc: panelsChoice.own ? "Use the edge's style" : ((BarLayout.panelStyleInfo.find(p => p.value === pane.info.panels) ?? { label: "" }).label)
            }].concat(BarLayout.panelStyleInfo)
            current: panelsChoice.own ? pane.info.panels : "follow"
            onPicked: v => BarLayout.setBlockStyle(pane.blk, "panels", v === "follow" ? undefined : v)
        }

        RowLayout {
            Layout.fillWidth: true
            visible: pane.info.hasPanelGap
            spacing: 12
            HoverHandler {
                onHoveredChanged: BarLayout.hoverGap(hovered, "panelGap", "", pane.blk)
            }
            CustomText {
                Layout.preferredWidth: 120
                content: "Gap to its panels"
                size: 12
            }
            EditStepper {
                readonly property bool own: BarLayout.blockStyle(pane.blk, "panelGap", null) !== null
                Layout.fillWidth: true
                value: Math.round(BarLayout.blockPanelGap(pane.blk))
                from: 0
                to: 40
                stepSize: 2
                canAuto: true
                isAuto: !own
                autoLabel: "Like the edge"
                autoText: Math.round(BarLayout.blockPanelGap(pane.blk)) + " px"
                offValue: Math.round(BarLayout.blockPanelGap(pane.blk))
                onPicked: v => {
                    BarLayout.setBlockStyle(pane.blk, "panelGap", v)
                    BarLayout.flashGap("panelGap", "", pane.blk)
                }
                onAutoPicked: BarLayout.setBlockStyle(pane.blk, "panelGap", null)
            }
        }
    }
}
