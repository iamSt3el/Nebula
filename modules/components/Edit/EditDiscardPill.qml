import QtQuick
import qs.modules.settings

EditPill {
    id: pill

    property bool armed: false
    property bool brief: false

    icon: pill.armed ? "warning" : ""
    label: !pill.armed ? "Discard"
        : pill.brief ? "Discard " + EditSession.changes + "?"
        : "Discard " + EditSession.changes + (EditSession.changes === 1 ? " change?" : " changes?")
    alarm: pill.armed
    usable: EditSession.changes > 0 || pill.armed
    tip: pill.armed ? "Press again to put everything back · Esc cancels" : "Put everything back as it was when you opened edit mode"
    onClicked: {
        if (!pill.armed) {
            pill.armed = true
            disarm.restart()
            return
        }
        pill.armed = false
        disarm.stop()
        EditSession.discard()
    }

    Timer {
        id: disarm
        interval: 3500
        onTriggered: pill.armed = false
    }

    Connections {
        target: GlobalStates
        function onEditModeChanged() { pill.armed = false }
    }
}
