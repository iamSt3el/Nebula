import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import Qt.labs.platform

ColumnLayout {
    id: row

    required property string area
    property bool fixed: false

    readonly property var target: ServiceHyprConfig.target(row.area)
    readonly property bool own: row.target.mode === "own"
    readonly property string file: ServiceHyprConfig.fileOf(row.area)
    readonly property var status: ServiceHyprConfig.statusOf(row.area)
    readonly property bool unloaded: !!row.status && row.status.exists && !row.status.required

    readonly property bool isCustomCard: true
    readonly property bool autoRadius: true
    readonly property bool stageDense: !!row.parent && row.parent.stageDense === true
    property bool joinTop: false
    property bool joinBottom: false

    function _updateRadius() {
        if (!row.parent)
            return
        const ch = row.parent.children
        let at = -1
        for (let i = 0; i < ch.length; i++)
            if (ch[i] === row)
                at = i
        const near = dir => {
            for (let i = at + dir; i >= 0 && i < ch.length; i += dir)
                if (ch[i].visible)
                    return ch[i].isCustomCard === true
            return false
        }
        row.joinTop = near(-1)
        row.joinBottom = near(1)
    }

    Component.onCompleted: Qt.callLater(row._updateRadius)
    onVisibleChanged: Qt.callLater(row._updateRadius)

    Layout.fillWidth: true
    spacing: 3

    StageRow {
        autoRadius: false
        topRadius: row.joinTop ? 5 : 20
        bottomRadius: row.unloaded || row.joinBottom ? 5 : 20
        icon: row.own ? "description" : "folder_special"
        tonal: false
        title: "Saved in " + ServiceHyprConfig.prettyPath(row.file)
        subtitle: row.own
            ? "Nebula only writes inside its marked block at the end of this file"
            : (row.status && row.status.exists ? "A file Nebula owns, loaded from your hyprland.lua" : "Created the first time you change something here")

        M3Button {
            visible: !row.fixed
            variant: "tonal"
            icon: "edit_document"
            label: row.own ? "Other file" : "Use my file"
            onClicked: {
                GlobalStates.fileDialogOpen = true
                picker.open()
            }
        }

        M3Button {
            visible: row.own
            variant: "text"
            label: "Nebula file"
            onClicked: ServiceHyprConfig.setTarget(row.area, "nebula", "")
        }

        M3Button {
            visible: !!row.status && row.status.exists
            variant: "text"
            icon: "delete_sweep"
            label: row.own ? "Remove block" : "Clear"
            onClicked: ServiceHyprConfig.removeBlock(row.area)
        }
    }

    StageRow {
        visible: row.unloaded
        autoRadius: false
        topRadius: 5
        bottomRadius: row.joinBottom ? 5 : 20
        icon: "warning"
        danger: true
        title: "Hyprland doesn't load this file"
        subtitle: row.status && row.status.module !== ""
            ? "Add require(\"" + row.status.module + "\") to your hyprland.lua, or let Nebula add it"
            : "Pick a file inside ~/.config/hypr so Hyprland can load it"

        M3Button {
            visible: !!row.status && row.status.module !== ""
            variant: "tonal"
            label: "Add it"
            onClicked: ServiceHyprConfig.requireFile(row.area)
        }
    }

    FileDialog {
        id: picker
        title: "Choose the file for " + (ServiceHyprConfig.areaNames[row.area] ?? row.area)
        folder: Qt.resolvedUrl(ServiceHyprConfig.hyprDir)
        nameFilters: ["Lua files (*.lua)"]
        fileMode: FileDialog.OpenFile
        onAccepted: {
            GlobalStates.fileDialogOpen = false
            ServiceHyprConfig.setTarget(row.area, "own", Paths.fromUrl(picker.file))
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }
}
