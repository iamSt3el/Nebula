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
    readonly property var styleChoices: pane.info.styleSpec ? pane.info.styleSpec.choices : []
    readonly property bool inlineStyle: pane.styleChoices.length > 1 && pane.styleChoices.length <= 4
    readonly property bool styleSheet: pane.styleChoices.length > 4

    mode: "item"
    radius: 26
    implicitWidth: toolRow.implicitWidth + 12
    implicitHeight: 52

    RowLayout {
        id: toolRow
        anchors.centerIn: parent
        spacing: 2

        EditKit.Pill {
            icon: "arrow_back"
            tip: "Back · Esc"
            onClicked: pane.host.deselect()
        }

        BarEditGrip {
            host: pane.host
            tip: "Drag to move"
            starter: () => {
                const id = pane.host.sel
                const blk = pane.host.blockOfItem(id)
                if (!blk)
                    return false
                pane.host.editor.beginItem(id, blk.id, blk.items.indexOf(id), pane.host.selRect.width)
                return true
            }
        }

        Rectangle {
            id: nameBtn
            implicitHeight: 40
            implicitWidth: nameRow.implicitWidth + 22
            radius: nameArea.pressed ? 12 : 20
            color: nameArea.containsMouse && pane.styleSheet ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
            Behavior on color { EffectsColorAnim { speed: "fast" } }
            Behavior on radius { SpatialAnim { speed: "fast" } }

            RowLayout {
                id: nameRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: Colors.primaryContainer
                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: pane.info.entry ? pane.info.entry.icon : "widgets"
                        iconSize: 15
                        customColor: Colors.primaryContainerText
                    }
                }

                CustomText {
                    content: !pane.info.entry ? ""
                        : pane.styleSheet && pane.info.styleLabel !== "" ? pane.info.styleLabel + " · " + pane.info.entry.label
                        : pane.info.entry.label
                    size: 13
                    weight: 600
                }

                MaterialIconSymbol {
                    visible: pane.styleSheet
                    content: "chevron_right"
                    iconSize: 18
                    customColor: Colors.surfaceVariantText
                }
            }

            MouseArea {
                id: nameArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: pane.styleSheet
                cursorShape: Qt.PointingHandCursor
                onClicked: pane.host.pop = "style"
            }

            CustomToolTip { content: "Pick a style"; visible: nameArea.containsMouse && pane.styleSheet }
        }

        M3ButtonGroup {
            visible: pane.inlineStyle
            Layout.leftMargin: 6
            Layout.preferredHeight: 36
            height: 36
            textSize: 12
            model: pane.inlineStyle ? pane.styleChoices.map(c => ({ value: c.value, label: c.label, icon: c.icon ?? "" })) : []
            activeCheck: function(v) { return pane.info.styleValue === v }
            onSegmentClicked: v => BarLayout.setOption(pane.host.sel, "style", v)
        }

        Row {
            Layout.leftMargin: 10
            Layout.rightMargin: 8
            spacing: 7
            visible: pane.info.placed

            Repeater {
                model: pane.info.colorSpec ? pane.info.colorSpec.choices : pane.host.tints

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: dot
                    required property var modelData
                    readonly property bool on: pane.info.colorSpec ? pane.info.colorValue === dot.modelData.value
                                                                  : pane.info.tint === dot.modelData.value
                    width: 22
                    height: 22
                    radius: 11
                    color: dot.modelData.value === "none" ? Colors.surfaceContainerHighest : BarLayout.roleColor(dot.modelData.value)

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: dot.modelData.value === "none"
                        content: "format_color_reset"
                        iconSize: 14
                        customColor: Colors.surfaceVariantText
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        radius: 15
                        color: "transparent"
                        border.width: 2
                        border.color: Colors.primary
                        visible: dot.on
                    }

                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (pane.info.colorSpec)
                                BarLayout.setOption(pane.host.sel, "color", dot.modelData.value)
                            else
                                BarLayout.setItemStyle(pane.host.sel, "tint", dot.modelData.value)
                        }
                    }

                    CustomToolTip {
                        content: dot.modelData.label ?? ""
                        visible: dotArea.containsMouse && (dot.modelData.label ?? "") !== ""
                    }
                }
            }
        }

        EditKit.Divider { Layout.leftMargin: 4; Layout.rightMargin: 4 }

        EditKit.Pill {
            visible: pane.info.panel !== null
            icon: pane.info.panel ? pane.info.panel.icon : ""
            label: pane.info.panel ? pane.info.panel.label + " panel" : ""
            lit: true
            tip: "Preview its panel and change how it opens"
            onClicked: pane.host.openStage(pane.host.sel)
        }
        EditKit.Pill {
            icon: "tune"
            label: "Settings"
            tonal: true
            tip: "Everything about this item · Enter"
            onClicked: pane.host.openOptions()
        }
        EditKit.Pill {
            visible: pane.info.placed
            icon: "delete"
            danger: true
            tip: "Remove from the bar · Del"
            onClicked: pane.host.removeItem()
        }
    }
}
