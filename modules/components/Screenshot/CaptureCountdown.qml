pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Scope {
    id: scope

    Loader {
        active: ServiceTools.countingDown
        visible: active

        sourceComponent: PanelWindow {
            id: win

            screen: ServiceTools.countdownScreen
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            WlrLayershell.namespace:     "quickshell:countdown"
            WlrLayershell.layer:         WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode:               ExclusionMode.Ignore

            mask: Region { item: pill }

            readonly property var geo: ServiceTools.countdownRect
            readonly property bool partial: win.geo !== null
            readonly property rect area: win.partial
                ? Qt.rect(win.geo.x - (win.screen?.x ?? 0), win.geo.y - (win.screen?.y ?? 0), win.geo.w, win.geo.h)
                : Qt.rect(0, 0, win.width, win.height)

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: ServiceTools.cancelCountdown()

                CaptureLine {
                    id: line
                    anchors.fill: parent
                    visible: win.partial
                    area: win.area
                    headColor: Colors.tertiary

                    NumberAnimation on progress {
                        from: 0
                        to: 1
                        duration: ServiceTools.captureDelay * 1000
                    }
                }

                CapturePill {
                    id: pill
                    area: win.area
                    insideAllowed: true

                    Item {
                        width: 48
                        height: parent.height
                        CustomText {
                            anchors.centerIn: parent
                            content: ServiceTools.countdownRemaining.toString()
                            size: 24
                            weight: 700
                            customColor: Colors.primary
                            font.features: { "tnum": 1 }
                        }
                    }

                    M3Button {
                        variant: "tonal"
                        label: "Cancel"
                        onClicked: ServiceTools.cancelCountdown()
                    }
                }
            }
        }
    }
}
