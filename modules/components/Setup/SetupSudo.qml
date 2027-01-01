import Quickshell.Io
import QtQuick

Item {
    id: root

    property bool checking: false
    property string _pending: ""

    signal accepted(string password)
    signal refused(string message)

    visible: false

    function check(password) {
        if (root.checking)
            return
        root.checking = true
        root._pending = password
        proc.stdinEnabled = true
        proc.running = true
    }

    Process {
        id: proc

        command: ["sudo", "-k", "-S", "-p", "", "true"]
        stdinEnabled: true

        onStarted: {
            proc.write(root._pending + "\n")
            proc.stdinEnabled = false
        }

        stderr: StdioCollector {
            id: said
        }

        onExited: code => {
            const pw = root._pending
            root._pending = ""
            root.checking = false
            if (code === 0) {
                root.accepted(pw)
                return
            }
            const msg = said.text.trim()
            root.refused(msg.indexOf("not in the sudoers") >= 0 || msg.indexOf("not allowed") >= 0
                ? "This user can't use sudo, so Nebula can't install packages."
                : "That password didn't work. Try again.")
        }
    }
}
