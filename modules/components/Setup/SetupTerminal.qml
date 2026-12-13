import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    function note(exists) {
        if (root.setup.installMode)
            return exists ? "Backs yours up" : "New"
        return exists ? "Replaces yours, after a backup" : "Not set up"
    }

    title: "Terminal"
    note: root.setup.installMode ? "" : "Tick to (re)apply"

    SetupRow {
        kind: "check"
        label: "kitty theme and font"
        detail: root.note(root.setup.hasKittyConf)
        checked: root.setup.kitty
        onToggled: on => root.setup.kitty = on
    }

    SetupRow {
        kind: "check"
        label: "Starship prompt"
        detail: root.note(root.setup.hasStarship)
        checked: root.setup.starship
        onToggled: on => root.setup.starship = on
    }

    SetupRow {
        kind: "check"
        label: "Nebula greeter"
        detail: root.setup.hasGreeter ? (root.setup.installMode ? "Already on" : "On") : "fastfetch, in your palette"
        checked: root.setup.greeter
        onToggled: on => root.setup.greeter = on
    }
}
