import QtQuick
import qs.modules.components.Edit

EditSurfacePane {
    id: home

    required property Item host
    readonly property alias row: capRow

    mode: "home"
    radius: 28
    implicitWidth: capRow.implicitWidth + 12
    implicitHeight: 56

    EditCapsuleRow {
        id: capRow
        anchors.centerIn: parent
        addLabel: "Add"
        addLit: home.host.shelfOpen
        actions: [
            { key: "panels", icon: "view_quilt", label: "Panels", lit: home.host.stage }
        ]
        onAdd: home.host.toggleShelf()
        onAction: key => home.host.capAction(key)
    }
}
