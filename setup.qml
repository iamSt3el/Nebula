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
    readonly property bool installing: Quickshell.env("NEBULA_SETUP_MODE") === "install"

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

    LazyLoader {
        active: shellRoot.installing

        PanelWindow {
            id: stage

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
                focus: true
                onClosed: Qt.quit()
            }
        }
    }

    LazyLoader {
        active: !shellRoot.installing

        PanelWindow {
            id: panel

            screen: shellRoot.chosenScreen ?? Quickshell.screens[0]
            implicitWidth: 1120
            implicitHeight: 720
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "nebula-setup"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: content.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

            SetupContent {
                id: content

                anchors.fill: parent
                updateMode: Quickshell.env("NEBULA_SETUP_MODE") === "update"
                onClosed: Qt.quit()
            }
        }
    }
}
