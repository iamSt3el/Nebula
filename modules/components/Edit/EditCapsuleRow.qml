pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

RowLayout {
    id: row
    spacing: 4

    property var actions: []
    property string addLabel: "Add"
    property bool addLit: false
    property bool historyOpen: false
    property bool moreOpen: false
    property bool morePage: false
    signal add
    signal more
    signal layerAgain
    signal action(string key)

    function closeAll() {
        if (row.moreOpen) {
            row.moreOpen = false
            return true
        }
        if (row.historyOpen) {
            row.historyOpen = false
            return true
        }
        if (discardPill.armed) {
            discardPill.armed = false
            return true
        }
        return false
    }

    Connections {
        target: GlobalStates
        function onEditModeChanged() {
            row.historyOpen = false
            row.moreOpen = false
        }
        function onEditLayerChanged() {
            row.historyOpen = false
            row.moreOpen = false
        }
    }

    EditLayerSwitch {
        onAgain: row.layerAgain()
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        Layout.leftMargin: 4
        Layout.rightMargin: 2
        implicitWidth: 1
        implicitHeight: 24
        color: Colors.outlineVariant
    }

    EditPill {
        icon: "add"
        label: row.addLabel
        tonal: !row.addLit
        lit: row.addLit
        tip: GlobalStates.editLayer === "desktop" ? "Add a widget · A" : "Add items and blocks · A"
        onClicked: row.add()
    }

    EditPill {
        icon: "undo"
        usable: EditSession.canUndo
        lit: row.historyOpen
        tip: EditSession.canUndo ? "Undo: " + EditSession.undoLabel + " · hold for the list" : ""
        onClicked: EditSession.undo()
        onHeld: row.historyOpen = !row.historyOpen
    }

    EditPill {
        icon: "redo"
        usable: EditSession.canRedo
        tip: EditSession.canRedo ? "Redo: " + EditSession.redoLabel : ""
        onClicked: EditSession.redo()
    }

    Repeater {
        model: row.actions

        delegate: EditPill {
            required property var modelData
            icon: modelData.icon ?? ""
            label: modelData.label ?? ""
            lit: modelData.lit ?? false
            danger: modelData.danger ?? false
            alarm: modelData.alarm ?? false
            tip: modelData.tip ?? ""
            onClicked: row.action(modelData.key)
        }
    }

    readonly property real moreX: morePill.x + morePill.width / 2

    EditPill {
        id: morePill
        icon: "more_horiz"
        lit: row.moreOpen
        tonal: row.moreOpen
        tip: "More: keys, peek, settings"
        onClicked: {
            row.historyOpen = false
            if (row.morePage)
                row.more()
            else
                row.moreOpen = !row.moreOpen
        }
    }

    EditDiscardPill {
        id: discardPill
    }

    EditPill {
        icon: "check"
        label: "Done"
        filled: true
        tip: "Ctrl+S"
        onClicked: GlobalStates.closeEdit()
    }
}
