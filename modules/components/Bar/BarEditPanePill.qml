import QtQuick
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    readonly property alias row: capRow

    mode: "pill"
    radius: 28
    implicitWidth: capRow.implicitWidth + 12
    implicitHeight: 56

    EditCapsuleRow {
        id: capRow
        anchors.centerIn: parent
        addLabel: "Add"
        addLit: pane.host.shelfOpen
        morePage: true
        actions: [
            { key: "panels", icon: "view_quilt", label: "Panels", lit: pane.host.stage }
        ]
        onAdd: pane.host.toggleShelf()
        onAction: key => pane.host.capAction(key)
        onMore: pane.host.pop = "more"
        onLayerAgain: pane.host.leaveStage()
    }
}
