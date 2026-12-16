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
    readonly property string edgeName: pane.info.side.charAt(0).toUpperCase() + pane.info.side.slice(1)
    readonly property bool ownSpacing: pane.info.ownLift || pane.info.hasOwnHeight || pane.info.hasOwnGap
    readonly property bool ownPanels: BarLayout.ownPanels(pane.blk) !== ""
    readonly property bool ownPanelGap: BarLayout.blockStyle(pane.blk, "panelGap", null) !== null
    readonly property var cornerChoices: [
        { value: "follow", label: "Like the edge" },
        { value: "square", label: "Square" },
        { value: "soft", label: "Soft" },
        { value: "round", label: "Round" }
    ]
    readonly property var corners: pane.info.corners
    readonly property real full: pane.info.full
    property alias page: pager.page
    property bool linked: false

    function back() {
        pager.back()
    }

    function valueOf(k) {
        return pane.info.cornerValue(k)
    }

    function nudge(k, d) {
        const n = Math.max(0, Math.min(pane.full, pane.valueOf(k) + d))
        BarLayout.setBlockCorner(pane.blk, pane.linked ? "all" : k, n)
    }

    onActiveChanged: if (!pane.active) pager.page = ""
    onBlkChanged: pager.page = ""

    mode: "blockMore"
    radius: 28
    implicitWidth: 400
    implicitHeight: pager.implicitHeight + 32

    EditPager {
        id: pager
        x: 16
        y: 16
        width: pane.implicitWidth - 32

        EditPage {
            name: ""

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 8
                spacing: 12

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 15
                    color: Colors.primaryContainer

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: pane.info.side === "left" || pane.info.side === "right" ? "view_agenda" : "view_column"
                        iconSize: 24
                        fill: 1
                        customColor: Colors.primaryContainerText
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 100000
                    spacing: 0

                    CustomText {
                        Layout.fillWidth: true
                        content: pane.info.name
                        elide: Text.ElideRight
                        size: 17
                        weight: 600
                    }
                    CustomText {
                        Layout.fillWidth: true
                        content: pane.edgeName + " edge · " + (pane.info.split ? "split into shapes" : pane.info.shape === "pill" ? "one pill" : "block")
                        elide: Text.ElideRight
                        size: 12
                        customColor: Colors.surfaceVariantText
                    }
                }

                M3IconButton {
                    icon: "close"
                    tip: "Close · Esc"
                    onClicked: pane.host.pop = ""
                }
            }

            EditListRow {
                icon: "space_bar"
                label: "Spacing"
                value: pane.ownSpacing ? "Its own" : "Like the edge"
                nav: true
                onClicked: pager.go("spacing")
            }
            EditListRow {
                icon: "palette"
                label: "Look"
                value: (pane.host.tints.find(t => t.value === pane.info.tint) ?? { label: "None" }).label
                    + " · " + (pane.info.split ? "Split" : pane.info.customCorners ? "Own corners"
                        : (pane.cornerChoices.find(c => c.value === pane.info.corner) ?? { label: "" }).label)
                nav: true
                onClicked: pager.go("look")
            }

            EditListRow {
                section: true
                label: "Panels"
            }
            EditListRow {
                icon: "open_in_new"
                label: "Panels open"

                EditDropdown {
                    options: [{ value: "follow", label: "Like the edge" }].concat(BarLayout.panelStyleInfo.map(p => ({ value: p.value, label: p.label })))
                    current: pane.ownPanels ? pane.info.panels : "follow"
                    onPicked: v => BarLayout.setBlockStyle(pane.blk, "panels", v === "follow" ? undefined : v)
                }
            }
            EditListRow {
                visible: pane.info.hasPanelGap
                icon: "vertical_distribute"
                label: "Gap to its panels"
                sub: pane.ownPanelGap ? "" : "Like the edge"
                onHoveredChanged: BarLayout.hoverGap(hovered, "panelGap", "", pane.blk)

                EditKit.Pill {
                    visible: pane.ownPanelGap
                    icon: "restart_alt"
                    box: 32
                    tip: "Like the edge"
                    onClicked: BarLayout.setBlockStyle(pane.blk, "panelGap", null)
                }
                EditStepper {
                    boxWidth: 116
                    boxColor: Colors.surfaceContainerHighest
                    value: Math.round(BarLayout.blockPanelGap(pane.blk))
                    from: 0
                    to: 40
                    stepSize: 2
                    onPicked: v => {
                        BarLayout.setBlockStyle(pane.blk, "panelGap", v)
                        BarLayout.flashGap("panelGap", "", pane.blk)
                    }
                }
            }

            Item {
                visible: matchRow.visible
                implicitHeight: 8
            }
            EditListRow {
                id: matchRow
                visible: pane.blk !== "" && BarLayout.blockHasOwnStyle(pane.blk)
                icon: "sync"
                label: "Match the edge"
                sub: "Use the edge's spacing, corners and panel style again"
                accent: true
                clickable: true
                onClicked: BarLayout.matchEdge(pane.blk)
            }
        }

        EditPage {
            name: "spacing"
            title: "Spacing"
            canReset: pane.ownSpacing
            resetLabel: "Like the edge"
            onReset: {
                BarLayout.setBlockStyle(pane.blk, "edgeGap", undefined)
                BarLayout.setBlockStyle(pane.blk, "height", undefined)
                BarLayout.setBlockStyle(pane.blk, "gapBefore", undefined)
            }

            EditListRow {
                icon: "vertical_align_top"
                label: "Lift off the edge"
                sub: pane.info.ownLift ? "" : "Like the edge"
                onHoveredChanged: BarLayout.hoverGap(hovered, "edges", pane.info.side, pane.blk)

                EditKit.Pill {
                    visible: pane.info.ownLift
                    icon: "restart_alt"
                    box: 32
                    tip: "Like the edge"
                    onClicked: BarLayout.setBlockStyle(pane.blk, "edgeGap", undefined)
                }
                EditStepper {
                    boxWidth: 116
                    boxColor: Colors.surfaceContainerHighest
                    value: Math.round(pane.info.lift)
                    from: 0
                    to: 60
                    stepSize: 1
                    onPicked: v => {
                        BarLayout.setBlockStyle(pane.blk, "edgeGap", v)
                        BarLayout.flashGap("edges", pane.info.side, pane.blk)
                    }
                }
            }
            EditListRow {
                visible: pane.info.pillShape
                icon: "height"
                label: "Height"
                sub: pane.info.hasOwnHeight ? "" : "Like the edge"

                EditKit.Pill {
                    visible: pane.info.hasOwnHeight
                    icon: "restart_alt"
                    box: 32
                    tip: "Like the edge"
                    onClicked: BarLayout.setBlockStyle(pane.blk, "height", undefined)
                }
                EditStepper {
                    boxWidth: 116
                    boxColor: Colors.surfaceContainerHighest
                    value: Math.round(pane.info.heightNow)
                    from: 20
                    to: 96
                    stepSize: 2
                    onPicked: v => BarLayout.setBlockStyle(pane.blk, "height", v)
                }
            }
            EditListRow {
                visible: pane.info.hasPrev
                icon: "view_column"
                label: "Space before it"
                sub: pane.info.hasOwnGap ? "" : "Like the edge"

                EditKit.Pill {
                    visible: pane.info.hasOwnGap
                    icon: "restart_alt"
                    box: 32
                    tip: "Like the edge"
                    onClicked: BarLayout.setBlockStyle(pane.blk, "gapBefore", undefined)
                }
                EditStepper {
                    boxWidth: 116
                    boxColor: Colors.surfaceContainerHighest
                    value: Math.round(pane.info.gapNow)
                    from: 0
                    to: 60
                    stepSize: 1
                    onPicked: v => BarLayout.setBlockStyle(pane.blk, "gapBefore", v)
                }
            }
        }

        EditPage {
            name: "look"
            title: "Look"

            EditListRow {
                icon: "format_color_fill"
                label: "Colour"

                EditDropdown {
                    options: pane.host.tints
                    current: pane.info.tint
                    onPicked: v => BarLayout.setBlockStyle(pane.blk, "tint", v)
                }
            }
            EditListRow {
                visible: pane.info.fadable
                icon: "opacity"
                label: "Opacity"

                EditStepper {
                    boxWidth: 116
                    boxColor: Colors.surfaceContainerHighest
                    value: pane.info.opacityPct
                    from: 0
                    to: 100
                    stepSize: 10
                    unit: "%"
                    onPicked: v => BarLayout.setBlockStyle(pane.blk, "opacity", v >= 100 ? undefined : v)
                }
            }
            EditListRow {
                visible: pane.info.shape === "pill"
                icon: "splitscreen"
                label: "Split into shapes"
                sub: "Each item gets its own shape"

                CustomToogle {
                    isToggleOn: pane.info.split
                    onToggled: state => BarLayout.setBlockSplit(pane.blk, state)
                }
            }
            EditListRow {
                visible: !pane.info.split
                icon: "rounded_corner"
                label: "Corners"

                EditDropdown {
                    options: pane.cornerChoices
                    current: pane.info.customCorners ? "" : pane.info.corner
                    fallback: "Each corner"
                    onPicked: v => pane.info.setCorner(v)
                }
            }
            EditListRow {
                visible: !pane.info.split
                icon: "crop_free"
                label: "Each corner"
                value: pane.info.customCorners ? "Set one by one" : ""
                nav: true
                onClicked: pager.go("corners")
            }
        }

        EditPage {
            name: "corners"
            depth: 2
            back: "look"
            title: "Each corner"
            canReset: pane.info.customCorners
            onReset: BarLayout.setBlockCorner(pane.blk, "all", null)

            EditListRow {
                icon: pane.linked ? "link" : "link_off"
                label: "Change all together"

                CustomToogle {
                    isToggleOn: pane.linked
                    onToggled: state => pane.linked = state
                }
            }

            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10
                Layout.bottomMargin: 4
                columns: 3
                rowSpacing: 8
                columnSpacing: 12

                EditCornerStep { key: "tl"; card: pane }
                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    Layout.rowSpan: 2
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: 72
                    implicitHeight: 44
                    readonly property real k: 44 / Math.max(1, pane.full * 2)
                    color: Colors.secondaryContainer
                    topLeftRadius: pane.valueOf("tl") * k
                    topRightRadius: pane.valueOf("tr") * k
                    bottomRightRadius: pane.valueOf("br") * k
                    bottomLeftRadius: pane.valueOf("bl") * k
                }
                EditCornerStep { key: "tr"; card: pane }
                EditCornerStep { key: "bl"; card: pane }
                EditCornerStep { key: "br"; card: pane }
            }
        }
    }
}
