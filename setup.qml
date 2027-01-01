//@ pragma UseQApplication
//@ pragma Env QSG_ATLAS_WIDTH=512
//@ pragma Env QSG_ATLAS_HEIGHT=512
//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings
import qs.modules.components.Setup

ShellRoot {
    id: shellRoot

    property var chosenScreen: null
    readonly property string job: {
        const mode = Quickshell.env("NEBULA_SETUP_MODE") ?? ""
        return mode === "install" || mode === "update" ? mode : "setup"
    }

    function pickScreen() {
        if (shellRoot.chosenScreen)
            return
        const name = Hyprland.focusedMonitor?.name ?? ""
        const match = Quickshell.screens.find(s => s.name === name)
        if (match)
            shellRoot.chosenScreen = match
    }

    Connections {
        target: Hyprland
        function onFocusedMonitorChanged() { shellRoot.pickScreen() }
    }

    Component.onCompleted: {
        Features.manageReload = false
        Quickshell.watchFiles = false
        shellRoot.pickScreen()
    }

    PanelWindow {
        screen: shellRoot.chosenScreen ?? Quickshell.screens[0]
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region { item: install.hit }

        WlrLayershell.namespace: "nebula-setup"
        WlrLayershell.layer: install.browsing ? WlrLayer.Bottom : WlrLayer.Top
        WlrLayershell.keyboardFocus: install.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        SetupInstall {
            id: install

            anchors.fill: parent
            job: shellRoot.job
            focus: true
            onClosed: Qt.quit()
        }
    }
}
