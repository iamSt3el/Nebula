import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Scope {
    id: scope

    property bool loaded: false

    Connections {
        target: GlobalStates
        function onToolsWidgetOpenChanged() {
            if (GlobalStates.toolsWidgetOpen) {
                unloadTimer.stop()
                GlobalStates.toolsWidgetHurry = false
                scope.loaded = true
            } else {
                unloadTimer.restart()
            }
        }
    }

    Timer {
        id: unloadTimer
        interval: 10000
        onTriggered: if (!GlobalStates.toolsWidgetOpen) scope.loaded = false
    }
    LazyLoader {
        id: loader
        activeAsync: scope.loaded

        component: PanelWindow {
            id: panelWindow

            readonly property bool shouldOpen: GlobalStates.toolsWidgetOpen
            property real clock: 0
            property bool grabReady: false
            onClockChanged: if (panelWindow.shouldOpen && panelWindow.clock > 50) panelWindow.grabReady = true
            readonly property real openEnd: 1200
            readonly property real closeEnd: 700

            NumberAnimation {
                id: clockAnim
                target: panelWindow
                property: "clock"
                from: 0
            }

            function play() {
                const end = panelWindow.shouldOpen ? panelWindow.openEnd : panelWindow.closeEnd
                clockAnim.stop()
                panelWindow.grabReady = false
                panelWindow.clock = 0
                clockAnim.to = end
                clockAnim.duration = M3Motion.scaled(!panelWindow.shouldOpen && GlobalStates.toolsWidgetHurry ? end * 0.3 : end)
                clockAnim.start()
            }

            onShouldOpenChanged: panelWindow.play()
            Component.onCompleted: panelWindow.play()

            visible: panelWindow.shouldOpen || clockAnim.running
            onVisibleChanged: GlobalStates.toolsWidgetShown = panelWindow.visible
            Component.onDestruction: GlobalStates.toolsWidgetShown = false
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.namespace: "quickshell:toolsWidget"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: panelWindow.shouldOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Normal
            color: "transparent"
            property Region allInput: Region { item: scrim }
            property Region noInput: Region {}
            mask: panelWindow.shouldOpen ? panelWindow.allInput : panelWindow.noInput

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: scrim
                anchors.fill: parent
                color: Colors.scrim
                opacity: 0.4 * (panelWindow.shouldOpen ? Math.min(1, panelWindow.clock / 500)
                                                 : 1 - Math.min(1, panelWindow.clock / 350))

                MouseArea {
                    anchors.fill: parent
                    onClicked: GlobalStates.toolsWidgetOpen = false
                }
            }

            HyprlandFocusGrab {
                windows: [panelWindow]
                active: panelWindow.shouldOpen && panelWindow.grabReady
                onCleared: GlobalStates.toolsWidgetOpen = false
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: GlobalStates.toolsWidgetOpen = false
                Keys.onPressed: event => {
                    if (container.handleKey(event.key)) event.accepted = true
                }

                ToolsWidgetOverall {
                    id: container
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 24
                    clock: panelWindow.clock
                    opening: panelWindow.shouldOpen
                }
            }
        }
    }

    GlobalShortcut {
        name: "toolsWidget"
        onPressed: GlobalStates.toolsWidgetOpen = !GlobalStates.toolsWidgetOpen
    }
}
