import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

StageRow {
    id: row

    property string plugin: ""
    property string name: ""
    property string unlocks: ""

    readonly property string phase: Plugins.state(row.plugin)
    readonly property bool working: Plugins.building === row.plugin
    readonly property string failure: Plugins.errors[row.plugin] ?? ""
    readonly property string needs: Plugins.needs[row.plugin] ?? ""
    readonly property string fix: row.needs !== "" ? "sudo pacman -S --needed " + row.needs : ""
    property bool copied: false

    Component.onCompleted: if (Plugins.checked && !Plugins.ready(row.plugin) && Plugins.building === "") Plugins.check()
    visible: row.working || row.phase !== "ready"
    belowShown: row.working
    icon: row.failure !== "" ? "error" : row.phase === "login" ? "logout" : "construction"
    danger: row.failure !== "" && !row.working
    title: row.working ? "Building " + row.name.toLowerCase()
        : row.needs !== "" ? "Something is missing to build it"
        : row.failure !== "" ? "The build didn't finish"
        : row.phase === "login" ? "Log out and back in to start it"
        : row.phase === "old" ? row.name + " has to be built again"
        : row.name + " isn't built yet"
    subtitle: row.working ? Plugins.elapsed + " s · Usually under a minute. You can leave this page"
        : row.needs !== "" ? "Run this in a terminal, then try again: " + row.fix
        : row.failure !== "" ? row.failure
        : row.phase === "login" ? "It's built for the Hyprland you installed, and the older one is still running"
        : row.phase === "old" ? "An update changed something it was built with"
        : "Build it once on this computer to " + row.unlocks

    M3Button {
        visible: row.fix !== "" && !row.working
        variant: "tonal"
        icon: row.copied ? "check" : "content_copy"
        label: row.copied ? "Copied" : "Copy command"
        onClicked: {
            Quickshell.clipboardText = row.fix
            row.copied = true
        }
    }

    M3Button {
        visible: !row.working && row.phase !== "login"
        enabledButton: Plugins.building === ""
        icon: "construction"
        label: row.failure !== "" ? "Try again" : row.phase === "old" ? "Build again" : "Build"
        onClicked: {
            row.copied = false
            Plugins.build(row.plugin)
        }
    }

    below: M3WavyProgressBar {
        visible: row.working
        Layout.fillWidth: true
        Layout.preferredHeight: 12
        indeterminate: true
    }
}
