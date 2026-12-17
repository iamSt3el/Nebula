//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.settings
import qs.modules.utils
import "modules/services/ArrivalMotion.js" as Motion

ShellRoot {
    id: root

    property bool leaving: false
    property real fade: 1
    property real drift: 1

    property string fill: ""
    property real overscan: 0
    property string source: ""
    property bool rose: false
    readonly property string given: Quickshell.env("NEBULA_SPLASH_IMAGE") ?? ""

    function take() {
        if (root.source !== "")
            return
        if (root.given !== "") {
            const f = Quickshell.env("NEBULA_SPLASH_FILL") ?? ""
            root.fill = ["crop", "fill", "full"].indexOf(f) >= 0 ? f : "crop"
            root.overscan = Number(Quickshell.env("NEBULA_SPLASH_OVERSCAN") ?? 0) || 0
            root.source = root.given
            return
        }
        if (WallpaperTheme.wallpaperScreen === "")
            return
        root.fill = Settings.wallpaperFillOrDefault(SettingsConfig.general.wallpaperFill)
        root.overscan = (SettingsConfig.general.wallpaperGlide ?? true) && root.fill !== "full" ? 0.25 : 0
        root.source = WallpaperTheme.wallpaperScreen
    }

    Connections {
        target: root.given !== "" ? null : WallpaperTheme
        function onWallpaperScreenChanged() {
            root.take()
        }
    }

    Component.onCompleted: root.take()

    function reveal() {
        if (root.leaving)
            return
        root.leaving = true
        driftAnim.stop()
        outAnim.start()
    }

    IpcHandler {
        target: "splash"

        function reveal(): void {
            root.reveal()
        }
    }

    Timer {
        interval: 12000
        running: true
        onTriggered: root.reveal()
    }

    NumberAnimation {
        id: driftAnim
        target: root
        property: "drift"
        from: 1
        to: 0
        duration: 6000
        easing.type: Easing.OutCubic
    }

    ParallelAnimation {
        id: outAnim

        NumberAnimation {
            target: root
            property: "fade"
            to: 0
            duration: 350
            easing.type: Easing.InOutQuad
        }

        NumberAnimation {
            target: root
            property: "drift"
            to: 0
            duration: 350
            easing.type: Easing.OutQuad
        }

        onFinished: Qt.quit()
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: win

            required property var modelData
            property real rise: 0

            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:splash"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            NumberAnimation {
                id: riseAnim
                target: win
                property: "rise"
                from: 0
                to: 1
                duration: 500
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
            }

            Item {
                anchors.fill: parent
                opacity: root.fade
                layer.enabled: true

                Rectangle {
                    anchors.fill: parent
                    color: "black"
                }

                Item {
                    id: pic
                    anchors.fill: parent
                    visible: false

                    Image {
                        x: 0
                        width: win.width * (1 + root.overscan)
                        height: win.height
                        fillMode: root.fill === "full" ? Image.PreserveAspectFit
                            : root.fill === "fill" ? Image.Stretch : Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        source: root.source
                        onStatusChanged: if (status === Image.Ready && !root.leaving && !root.rose) {
                            root.rose = true
                            riseAnim.start()
                            driftAnim.start()
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: pic
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 48
                    blur: Motion.hold.blur
                    transform: Scale {
                        origin.x: win.width / 2
                        origin.y: win.height / 2
                        xScale: Motion.hold.zoom + Motion.hold.drift * root.drift
                        yScale: Motion.hold.zoom + Motion.hold.drift * root.drift
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: 1 - win.rise * (1 - Motion.hold.dark)
                }
            }
        }
    }
}
