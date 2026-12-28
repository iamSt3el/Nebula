pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Scope {
    id: scope

    readonly property var area: ServiceTools.recordingRect
    readonly property var areaScreen: ServiceTools.screenAt(scope.area)

    Loader {
        active: ServiceTools.isRecording && scope.area !== null && scope.areaScreen !== null
        visible: active

        sourceComponent: PanelWindow {
            id: win

            screen: scope.areaScreen
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:recording"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: pill.visible ? pill : null }

            readonly property rect area: scope.area
                ? Qt.rect(scope.area.x - win.screen.x, scope.area.y - win.screen.y, scope.area.w, scope.area.h)
                : Qt.rect(0, 0, 0, 0)
            readonly property bool sound: ServiceTools.audioMode !== "off"
            readonly property real heard: Math.max(ServiceRecLevels.micLevel, ServiceRecLevels.systemLevel)
            property real startedAt: 0
            property real elapsed: 0
            property real level: 0

            function tick() {
                win.elapsed = Math.max(0, (Date.now() - win.startedAt) / 1000)
                win.level += (win.heard - win.level) * 0.5
            }

            function markSpot(stamp) {
                const p = String(stamp).split(":").map(Number)
                return ((p[0] * 60 + p[1]) % 60) / 60
            }

            Component.onCompleted: {
                win.startedAt = Date.now() - ServiceTools.recordingSeconds * 1000
                if (win.sound) {
                    ServiceRecLevels.wantMic = ServiceTools.audioMode !== "system"
                    ServiceRecLevels.wantSystem = ServiceTools.audioMode !== "mic"
                }
                ServiceRecLevels.retain()
                fadeIn.start()
            }
            Component.onDestruction: ServiceRecLevels.release()

            Timer {
                interval: 66
                running: true
                repeat: true
                onTriggered: win.tick()
            }

            Item {
                id: body
                anchors.fill: parent
                opacity: 0
                EffectsAnim { id: fadeIn; target: body; property: "opacity"; to: 1; speed: "slow" }

                CaptureLine {
                    anchors.fill: parent
                    area: win.area
                    progress: win.elapsed % 60 / 60
                    draining: Math.floor(win.elapsed / 60) % 2 === 1
                    level: win.level
                    marks: ServiceTools.recordingMarks.map(win.markSpot)
                }

                CapturePill {
                    id: pill
                    area: win.area
                    bounds: Hyprland.monitorFor(win.screen)?.lastIpcObject?.reserved ?? [0, 0, 0, 0]

                    Item {
                        width: Math.max(time.implicitWidth, 44) + 12
                        height: parent.height
                        CustomText {
                            id: time
                            anchors.centerIn: parent
                            content: Math.floor(win.elapsed / 60) + ":" + String(Math.floor(win.elapsed % 60)).padStart(2, "0")
                            size: 16
                            weight: 700
                            font.features: { "tnum": 1 }
                        }
                    }

                    M3Button {
                        variant: "text"
                        icon: "bookmark_add"
                        label: ServiceTools.recordingMarks.length > 0 ? String(ServiceTools.recordingMarks.length) : ""
                        onClicked: ServiceTools.markMoment()
                        HoverHandler { id: markHover }
                        CustomToolTip { visible: markHover.hovered; content: "Mark this moment" }
                    }

                    Rectangle {
                        id: stop
                        width: stopRow.implicitWidth + 32
                        height: 40
                        radius: stopRipple.pressed ? 12 : 20
                        color: Colors.error
                        Behavior on radius { EffectsAnim { speed: "fast" } }

                        Row {
                            id: stopRow
                            anchors.centerIn: parent
                            spacing: 8
                            MaterialIconSymbol {
                                anchors.verticalCenter: parent.verticalCenter
                                content: "stop"
                                iconSize: 20
                                fill: 1
                                customColor: Colors.errorText
                            }
                            CustomText {
                                anchors.verticalCenter: parent.verticalCenter
                                content: "Stop"
                                size: 14
                                customColor: Colors.errorText
                            }
                        }

                        RippleEffect {
                            id: stopRipple
                            anchors.fill: parent
                            radius: stop.radius
                            hoverColor: Qt.alpha(Colors.errorText, 0.08)
                            rippleColor: Qt.alpha(Colors.errorText, 0.2)
                            onClicked: ServiceTools.stopRecording()
                        }
                    }
                }
            }
        }
    }
}
