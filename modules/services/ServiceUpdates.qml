pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    readonly property bool ready: true
    readonly property string cli: Quickshell.shellDir + "/bin/nebula"
    readonly property bool notifyOn: SettingsConfig.general.updateNotify ?? true

    property bool checking: false
    property bool checked: false
    property bool repo: false
    property int behind: 0
    property bool dirty: false
    property string current: ""
    property string latest: ""
    property string version: ""
    property string latestVersion: ""
    property string error: ""
    property var changes: []
    property double lastCheck: 0
    property string _notified: ""
    property bool _manual: false
    property string _signalled: ""

    signal found()

    readonly property bool available: root.repo && root.behind > 0
    readonly property string summary: root.checking ? "Checking GitHub…"
        : !root.checked ? "Not checked yet"
        : !root.repo ? "This copy doesn't follow GitHub"
        : root.error !== "" ? root.error
        : root.behind > 0 ? root.behind + (root.behind === 1 ? " new change" : " new changes") + " on GitHub"
        : "Up to date"

    function check(manual) {
        if (checkProc.running)
            return
        root._manual = !!manual
        root.checking = true
        checkProc.running = true
    }

    function openUpdater() {
        Quickshell.execDetached([root.cli, "setup", "--update"])
    }

    function _apply(text) {
        let s = null
        try {
            s = JSON.parse(text)
        } catch (e) {
            s = null
        }
        root.checking = false
        root.checked = true
        root.lastCheck = Date.now()
        if (!s)
            return
        root.repo = !!s.repo
        root.behind = s.behind ?? 0
        root.dirty = !!s.dirty
        root.current = s.current ?? ""
        root.latest = s.latest ?? ""
        root.version = s.version ?? ""
        root.latestVersion = s.latestVersion ?? ""
        root.error = s.error ?? ""
        root.changes = s.changes ?? []
        if (root.available && (root._manual || (!root.dirty && root._wanted() && root.latest !== root._signalled))) {
            root._signalled = root.latest
            root.found()
        }
        if (root.available && !root.dirty)
            root._maybeNotify()
    }

    function _wanted() {
        return root.notifyOn && root.latest !== (SettingsConfig.general.updateSnoozed ?? "")
    }

    function _maybeNotify() {
        if (notifyProc.running || root.latest === root._notified)
            return
        if (root._manual || !root._wanted())
            return
        root._notified = root.latest
        const n = root.behind
        const first = root.changes.length > 0 ? root.changes[0].subject : ""
        const body = (n === 1 ? "1 new change" : n + " new changes") + (first !== "" ? ". Latest: " + first : "")
        const title = root.latestVersion !== "" && root.latestVersion !== root.version
            ? "Nebula " + root.latestVersion + " is ready" : "Nebula update ready"
        notifyProc.command = ["notify-send", "--app-name=Nebula", "--app-icon=" + SettingsAppIcon.path,
                              "--action=update=Update", "--action=later=Later", "--wait",
                              title, body]
        notifyProc.running = true
    }

    Process {
        id: checkProc
        command: [root.cli, "update", "check", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root._apply(text)
        }
        onExited: code => {
            if (code !== 0)
                root.checking = false
        }
    }

    Process {
        id: notifyProc
        stdout: StdioCollector {
            onStreamFinished: {
                const a = text.trim()
                if (a === "update")
                    root.openUpdater()
                else if (a === "later")
                    SettingsConfig.general = Object.assign({}, SettingsConfig.general, { updateSnoozed: root.latest })
            }
        }
    }

    Timer {
        interval: 90 * 1000
        running: SettingsConfig.settingsReady
        onTriggered: root.check(false)
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        running: SettingsConfig.settingsReady
        repeat: true
        onTriggered: root.check(false)
    }
}
