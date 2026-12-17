import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

Scope {
    id: root
    signal readyToLaunch()
    signal failed()

    // Shared state for all greeter surfaces
    property string currentText: ""
    property string currentUser: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property int failedAttempts: 0
    property bool capsLockOn: false

    // Clear the failure text once the user starts typing
    onCurrentTextChanged: showFailure = false

    FileView {
        path: "/etc/passwd"
        blockLoading: false
        onLoaded: {
            if (root.currentUser !== "")
                return
            for (const line of text().split("\n")) {
                const f = line.split(":")
                const uid = parseInt(f[2])
                if (f.length >= 7 && uid >= 1000 && uid < 60000 && !/(nologin|false)$/.test(f[6])) {
                    root.currentUser = f[0]
                    return
                }
            }
        }
    }

    function tryUnlock() {
        if (currentUser === "" || currentText === "") return

        root.unlockInProgress = true
        Greetd.createSession(currentUser)
    }

    function launchSession() {
        // start-hyprland (/usr/bin/start-hyprland) rather than the Hyprland
        // binary directly — the wrapper sets up the session environment.
        Greetd.launch(["sh", "-c", "printf '\\033[2J\\033[3J\\033[H\\033[?25l'; exec start-hyprland >/dev/null 2>&1"], [], true)
    }

    // Handle authentication messages from greetd
    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {

            if (responseRequired) {
                // Send the password
                Greetd.respond(root.currentText)
            }
        }

        function onAuthFailure(message) {
            console.warn("Auth failed:", message)
            root.currentText = ""
            root.showFailure = true
            root.unlockInProgress = false
            root.failedAttempts += 1
            root.failed()
        }

        function onReadyToLaunch() {
            root.readyToLaunch()
        }

        function onError(error) {
            console.error("Greetd error:", error)
            root.showFailure = true
            root.unlockInProgress = false
            root.failed()
        }
    }
}
