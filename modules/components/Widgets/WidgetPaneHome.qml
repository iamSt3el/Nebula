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
        addLit: home.host.pop === "add"
        actions: [
            { key: "tidy", icon: "auto_awesome_motion", label: "Tidy" },
            { key: "look", icon: "palette", label: "Look", lit: home.host.pop === "look" }
        ]
        onAdd: home.host.toggleAdd()
        onAction: key => {
            if (key === "tidy")
                WidgetLayout.tidy()
            else if (key === "look")
                home.host.pop = home.host.pop === "look" ? "" : "look"
        }
    }
}
