import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

ColumnLayout {
    id: root

    spacing: 12

    readonly property bool busy: logoutTrack.auto || restartTrack.auto || shutdownTrack.auto
    readonly property Item heroItem: shutdownTrack.thumbItem
    readonly property var tracks: [logoutTrack, restartTrack, shutdownTrack]

    signal picked(string action)

    function press(action) {
        const track = root.tracks.find(t => t.action === action)
        if (!track) {
            root.picked(action)
            return
        }
        for (const t of root.tracks)
            if (t !== track) t.reset()
        track.slide()
    }

    function confirm() {}

    function back() {
        for (const t of root.tracks)
            t.reset()
    }

    function clear() {
        for (const t of root.tracks)
            t.clear()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        PowerActionTile {
            onPicked: action => root.picked(action)
            action: "lock"
            icon: "lock"
            label: "Lock"
            detail: "Keeps everything open"
            key: "L"
            tone: Colors.primaryContainer
            ink: Colors.primaryContainerText
        }
        PowerActionTile {
            onPicked: action => root.picked(action)
            action: "sleep"
            icon: "bedtime"
            label: "Sleep"
            detail: "Suspend to RAM"
            key: "S"
            tone: Colors.secondaryContainer
            ink: Colors.secondaryContainerText
        }
    }

    CustomText {
        Layout.leftMargin: 4
        Layout.topMargin: 6
        content: "Slide to confirm"
        size: 13
        weight: 600
        customColor: Colors.primary
    }

    PowerSlideTrack {
        id: logoutTrack
        onPicked: action => root.picked(action)
        action: "logout"
        icon: "logout"
        verb: "log out"
        key: "E"
        shape: "cookie9"
        trackColor: Colors.surfaceContainer
        fillColor: Colors.secondaryContainer
        thumbColor: Colors.secondaryContainerText
        thumbInk: Colors.secondaryContainer
        textColor: Colors.surfaceVariantText
    }
    PowerSlideTrack {
        id: restartTrack
        onPicked: action => root.picked(action)
        action: "restart"
        icon: "restart_alt"
        verb: "restart"
        key: "R"
        shape: "cookie9"
        trackColor: Colors.surfaceContainer
        fillColor: Colors.primaryContainer
        thumbColor: Colors.primary
        thumbInk: Colors.primaryText
        textColor: Colors.surfaceVariantText
    }
    PowerSlideTrack {
        id: shutdownTrack
        onPicked: action => root.picked(action)
        action: "shutdown"
        icon: "power_settings_new"
        verb: "shut down"
        key: "P"
        shape: "cookie9"
        trackColor: Qt.tint(Colors.surfaceContainer, Qt.alpha(Colors.errorContainer, 0.35))
        fillColor: Colors.errorContainer
        thumbColor: Colors.error
        thumbInk: Colors.errorText
        textColor: Colors.errorContainerText
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: 10

        MaterialIconSymbol {
            content: "info"
            iconSize: 16
            fill: 1
            customColor: Colors.primary
        }
        CustomText {
            Layout.fillWidth: true
            content: root.busy ? "Press Esc to stop" : "Let go before the end to cancel"
            size: 12
            weight: 400
            customColor: Colors.surfaceVariantText
            elide: Text.ElideRight
        }
    }
}
