import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host

    mode: "more"
    radius: 28
    implicitWidth: 340
    implicitHeight: col.implicitHeight + 28

    ColumnLayout {
        id: col
        x: 14
        y: 14
        width: pane.implicitWidth - 28
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            EditPill {
                box: 36
                icon: "arrow_back"
                tip: "Back · Esc"
                onClicked: pane.host.pop = ""
            }
            CustomText {
                Layout.fillWidth: true
                content: "More"
                size: 16
                weight: 600
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            EditListRow {
                icon: "keyboard"
                label: "Keys and shortcuts"
                value: "?"
                clickable: true
                onClicked: {
                    pane.host.pop = ""
                    GlobalStates.editKeysOpen = true
                }
            }
            EditListRow {
                id: peekRow
                icon: "visibility"
                label: "Peek at the result"
                value: "hold Space"
                clickable: true
                onHeldDownChanged: EditSession.peek = peekRow.heldDown
            }
            EditListRow {
                icon: "tune"
                label: "Bar settings"
                clickable: true
                onClicked: {
                    GlobalStates.closeEdit()
                    GlobalStates.settingsPage = 9
                    GlobalStates.settingsOpen = true
                }

                MaterialIconSymbol {
                    content: "open_in_new"
                    iconSize: 18
                    customColor: Colors.surfaceVariantText
                }
            }
        }

        EditListRow {
            danger: true
            icon: pane.host.resetArmed ? "warning" : "restart_alt"
            label: pane.host.resetArmed ? "Press again to reset the bar" : "Reset layout"
            sub: "Puts the default bar back · asks first"
            clickable: true
            onClicked: pane.host.resetBar()
        }
    }
}
