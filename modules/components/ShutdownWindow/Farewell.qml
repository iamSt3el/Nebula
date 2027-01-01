pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../customComponents/LogoMotion.js" as Motion

Scope {
    id: root

    Component.onCompleted: ServiceFarewell.available = true

    IpcHandler {
        target: "farewell"

        function preview(): void {
            ServiceFarewell.run("preview")
        }
    }

    readonly property string label: {
        const a = ServiceFarewell.action
        if (a === "restart" || a === "firmware")
            return "Back in a moment"
        if (a === "logout")
            return "See you soon"
        const h = new Date().getHours()
        return h >= 20 || h < 5 ? "Goodnight" : "See you later"
    }

    readonly property string doing: {
        const a = ServiceFarewell.action
        if (a === "restart")
            return "Restarting"
        if (a === "firmware")
            return "Restarting to firmware"
        if (a === "logout")
            return "Logging out"
        return "Shutting down"
    }

    Variants {
        model: ServiceFarewell.phase >= 2 ? Quickshell.screens : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:farewell"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            property real p: 0
            property bool held: false
            readonly property bool built: win.held || ServiceFarewell.phase >= 3

            readonly property real step: Motion.emph(Motion.seg(win.p, 0, 0.3))
            readonly property real fall: Motion.accel(Motion.seg(win.p, 0.62, 0.88))
            readonly property real k: 1 - 0.2 * win.step - 0.14 * win.fall
            readonly property real cardIn: Motion.emph(Motion.seg(win.p, 0.16, 0.34))
            readonly property real cardOut: Motion.accel(Motion.seg(win.p, 0.66, 0.8))
            readonly property real textOut: Motion.seg(win.p, 0.63, 0.7)
            readonly property real leave: Motion.emph(Motion.seg(win.p, 0.68, 0.9))

            Timer {
                id: heldTimer
                interval: 34
                onTriggered: {
                    win.held = true
                    ServiceFarewell.frameHeld()
                }
            }

            NumberAnimation {
                target: win
                property: "p"
                from: 0
                to: 1
                duration: ServiceFarewell.playMs
                running: ServiceFarewell.phase === 3
            }

            Rectangle {
                anchors.fill: parent
                visible: win.built
                color: "black"
            }

            Item {
                id: desk

                width: win.width * win.k
                height: win.height * win.k
                x: (win.width - desk.width) / 2
                y: win.height * 0.46 * (1 - win.k) + win.height * 0.07 * win.fall
                opacity: 1 - Motion.seg(win.fall, 0.35, 1)
                visible: desk.opacity > 0.01

                RectangularShadow {
                    anchors.fill: parent
                    radius: deskClip.radius
                    blur: 48
                    spread: 0
                    offset.y: 14
                    color: Qt.rgba(0, 0, 0, 0.6 * win.step)
                    visible: win.step > 0
                }

                ClippingRectangle {
                    id: deskClip

                    anchors.fill: parent
                    radius: 28 * win.step + 12 * win.fall
                    color: win.built ? "black" : "transparent"

                    ScreencopyView {
                        id: capture
                        anchors.fill: parent
                        captureSource: win.modelData
                        live: false
                        paintCursor: false
                        onHasContentChanged: if (hasContent) heldTimer.start()
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                        opacity: 0.45 * win.step + 0.35 * win.fall
                    }
                }
            }

            Item {
                id: card

                width: cardBox.width
                height: cardBox.height
                x: (win.width - card.width) / 2
                y: (win.height - card.height) / 2 + 14 * (1 - win.cardIn) + 18 * win.cardOut
                opacity: win.cardIn * (1 - win.cardOut)
                visible: win.built && card.opacity > 0.01

                RectangularShadow {
                    anchors.fill: cardBox
                    radius: 28
                    blur: 40
                    spread: 0
                    offset.y: 18
                    color: Qt.rgba(0, 0, 0, 0.55)
                }

                Rectangle {
                    id: cardBox

                    width: Math.max(300, cardRow.implicitWidth + 44)
                    height: cardRow.implicitHeight + 36
                    radius: 28
                    color: Colors.surfaceContainer

                    Row {
                        id: cardRow

                        x: 22
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 16

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 48
                            height: 48
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            opacity: 1 - win.textOut

                            CustomText {
                                content: root.doing
                                size: 17
                                weight: 600
                                customColor: Colors.surfaceText
                            }

                            CustomText {
                                content: root.label
                                size: 13
                                customColor: Colors.surfaceVariantText
                            }
                        }
                    }
                }
            }

            NebulaLogo {
                readonly property real slotX: card.x + cardRow.x + 24

                x: Motion.lerp(slotX, win.width / 2, win.leave) - width / 2
                y: win.height / 2 + 14 * (1 - win.cardIn) - height / 2
                width: 48 + 40 * win.leave
                height: width
                visible: card.visible || win.leave > 0
                opacity: win.cardIn
                recolours: false
                color: Qt.tint(Colors.primary, Qt.alpha(Colors.primaryFixedDim, win.leave))
                coreColor: Qt.tint(Colors.tertiary, Qt.alpha(Colors.tertiaryFixedDim, win.leave))
                motion: win.p < 0.66 ? "spin" : "collapse"
                progress: win.p < 0.66 ? Motion.seg(win.p, 0.16, 0.62) : Motion.seg(win.p, 0.66, 1)
            }

            Rectangle {
                anchors.fill: parent
                visible: ServiceFarewell.phase >= 4
                color: "black"
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                cursorShape: Qt.BlankCursor
            }
        }
    }
}
