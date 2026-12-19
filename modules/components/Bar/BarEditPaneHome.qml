pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.components.Edit

EditSurfacePane {
    id: home

    required property Item host
    property bool historyOpen: false

    mode: "home"
    radius: 28
    implicitWidth: 372
    implicitHeight: col.implicitHeight + 28

    onActiveChanged: if (!home.active) home.historyOpen = false

    function closeAll() {
        if (home.historyOpen) {
            home.historyOpen = false
            return true
        }
        if (discardPill.armed) {
            discardPill.armed = false
            return true
        }
        return false
    }

    function countFor(side) {
        return BarLayout.allBlocks.filter(b => b.edge === side).length
    }

    ColumnLayout {
        id: col
        x: 14
        y: 14
        width: home.implicitWidth - 28
        spacing: 10

        EditLayerSwitch {
            Layout.fillWidth: true
            wide: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Repeater {
                model: [
                    { side: "top", icon: "border_top", label: "Top" },
                    { side: "right", icon: "border_right", label: "Right" },
                    { side: "bottom", icon: "border_bottom", label: "Bottom" },
                    { side: "left", icon: "border_left", label: "Left" }
                ]

                EditListRow {
                    id: edgeRow
                    required property var modelData
                    readonly property bool off: BarLayout.edge(edgeRow.modelData.side).hidden === true
                    readonly property int count: home.countFor(edgeRow.modelData.side)
                    icon: edgeRow.modelData.icon
                    label: edgeRow.modelData.label
                    value: edgeRow.off ? "Hidden" : edgeRow.count === 0 ? "Empty" : edgeRow.count === 1 ? "1 block" : edgeRow.count + " blocks"
                    nav: true
                    onClicked: home.host.openEdge(edgeRow.modelData.side)
                }
            }
        }

        EditListRow {
            icon: "border_outer"
            label: "All edges"
            accent: true
            nav: true
            onClicked: home.host.openEdge("")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0

            EditPill {
                icon: "add"
                label: "Add"
                tonal: true
                tip: "Add items and blocks · A"
                onClicked: home.host.toggleShelf()
            }
            Item { Layout.fillWidth: true }
            EditPill {
                icon: "undo"
                usable: EditSession.canUndo
                lit: home.historyOpen
                tip: EditSession.canUndo ? "Undo: " + EditSession.undoLabel + " · hold for the list" : ""
                onClicked: EditSession.undo()
                onHeld: home.historyOpen = !home.historyOpen
            }
            Item { Layout.fillWidth: true }
            EditPill {
                icon: "redo"
                usable: EditSession.canRedo
                tip: EditSession.canRedo ? "Redo: " + EditSession.redoLabel : ""
                onClicked: EditSession.redo()
            }
            Item { Layout.fillWidth: true }
            EditPill {
                icon: "view_quilt"
                label: "Panels"
                tip: "Preview the panels and change how they open"
                onClicked: home.host.capAction("panels")
            }
            Item { Layout.fillWidth: true }
            EditPill {
                icon: "more_horiz"
                tip: "More: keys, peek, settings"
                onClicked: home.host.pop = "more"
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            EditDiscardPill {
                id: discardPill
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                brief: true
            }
            EditPill {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "check"
                label: "Done"
                filled: true
                tip: "Ctrl+S"
                onClicked: GlobalStates.closeEdit()
            }
        }
    }
}
