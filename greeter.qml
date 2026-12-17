import QtQuick
import Quickshell
import Quickshell.Services.Greetd
import Quickshell.Wayland
import qs.modules.components.LockScreen
import "modules/services/ArrivalMotion.js" as Motion

ShellRoot {
    id: shell

    property real close: 0

    Component.onCompleted: Quickshell.execDetached(["sh", "-c",
        "printf '\\033[2J\\033[3J\\033[H\\033[?25l' 2>/dev/null > \"/dev/tty${XDG_VTNR:-1}\""])

    GreeterContext {
        id: greeterContext

        onReadyToLaunch: closeAnim.start()
        onFailed: {
            closeAnim.stop()
            shell.close = 0
        }
    }

    NumberAnimation {
        id: closeAnim
        target: shell
        property: "close"
        from: 0
        to: 1
        duration: 900
        onFinished: greeterContext.launchSession()
    }

    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: win

            required property var modelData
            screen: modelData
            color: "black"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore

            readonly property real u: shell.close

            GreeterSurface {
                anchors.fill: parent
                context: greeterContext
                uiOpacity: 1 - Motion.std(Motion.seg(win.u, 0, 0.39))
                backdropScale: 1 + 0.04 * Motion.std(win.u)
            }

            Rectangle {
                anchors.fill: parent
                color: "black"
                visible: opacity > 0.001
                opacity: Motion.std(Motion.seg(win.u, 0.17, 0.94))
            }
        }
    }
}
