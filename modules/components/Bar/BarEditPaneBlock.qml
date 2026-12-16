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
    readonly property bool sideways: pane.host.blockEdge === "left" || pane.host.blockEdge === "right"

    mode: "block"
    radius: 26
    implicitWidth: blockRow.implicitWidth + 12
    implicitHeight: 52

    RowLayout {
        id: blockRow
        anchors.centerIn: parent
        spacing: 2

        EditKit.Pill {
            icon: "arrow_back"
            tip: "Back · Esc"
            onClicked: pane.host.deselect()
        }

        BarEditGrip {
            tip: "Drag to move the block"
            host: pane.host
            starter: () => {
                pane.host.editor.beginBlock(pane.host.selBlock)
                return true
            }
        }

        CustomText {
            Layout.leftMargin: 4
            Layout.rightMargin: 6
            content: pane.info.name
            size: 13
            weight: 600
        }

        RowLayout {
            visible: pane.info.valid
            spacing: 2

            EditKit.Pill {
                icon: "link"
                label: "With bar"
                box: 36
                lit: pane.info.position === "follow"
                tip: "Sit like the rest of the edge"
                onClicked: pane.info.pickPosition("follow")
            }
            EditKit.Pill {
                icon: pane.sideways ? (pane.host.blockEdge === "left" ? "align_horizontal_right" : "align_horizontal_left") : (pane.host.blockEdge === "top" ? "vertical_align_bottom" : "vertical_align_top")
                label: pane.info.position === "lift" ? "Lifted " + Math.round(pane.info.edgeNow) : "Lifted"
                box: 36
                lit: pane.info.position === "lift"
                tip: "Float above the rest of the bar · scroll to adjust"
                onClicked: pane.info.pickPosition("lift")
            }
            EditKit.Pill {
                icon: pane.sideways ? (pane.host.blockEdge === "left" ? "align_horizontal_left" : "align_horizontal_right") : (pane.host.blockEdge === "top" ? "vertical_align_top" : "vertical_align_bottom")
                label: "On edge"
                box: 36
                lit: pane.info.position === "edge"
                tip: "Sit on the screen edge"
                onClicked: pane.info.pickPosition("edge")
            }
            WheelStep {
                onStepped: dir => pane.info.nudgeLift(dir)
            }
            HoverHandler {
                onHoveredChanged: BarLayout.hoverGap(hovered, "edges", pane.info.side, pane.host.selBlock)
            }
        }

        EditKit.Divider {
            Layout.leftMargin: 4
            Layout.rightMargin: 4
        }

        Rectangle {
            id: tintBtn
            implicitHeight: 40
            implicitWidth: tintRow.implicitWidth + 18
            radius: tintArea.pressed ? 12 : 20
            color: "transparent"
            Behavior on radius { SpatialAnim { speed: "fast" } }

            RowLayout {
                id: tintRow
                anchors.centerIn: parent
                spacing: 4

                Rectangle {
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: 11
                    color: pane.info.tint === "none" ? "transparent" : BarLayout.roleColor(pane.info.tint)
                    border.width: pane.info.tint === "none" ? 2 : 0
                    border.color: Colors.outline
                }
                MaterialIconSymbol {
                    content: "chevron_right"
                    iconSize: 18
                    customColor: Colors.surfaceVariantText
                }
            }

            RippleEffect {
                id: tintArea
                anchors.fill: parent
                radius: tintBtn.radius
                hoverColor: Qt.alpha(Colors.surfaceText, 0.08)
                onClicked: pane.host.pop = "tint"
            }

            CustomToolTip { content: "Colour"; visible: tintArea.containsMouse }
        }

        EditKit.Pill {
            icon: "tune"
            label: "More"
            tonal: true
            tip: "Spacing, corners, colour and panels"
            onClicked: pane.host.pop = "block"
        }

        EditKit.Pill {
            visible: BarLayout.allBlocks.length > 1
            icon: "delete"
            danger: true
            tip: "Remove block · its items go to the drawer"
            onClicked: pane.host.removeBlock()
        }
    }
}
