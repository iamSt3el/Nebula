import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup

    signal done

    readonly property int clashes: root.setup.conflicts.length
    readonly property var short: ({ terminal: "Open kitty", close: "Close window", fullscreen: "Fullscreen", workspace: "Workspace" })
    readonly property var wanted: ({ overview: "All windows", wallpaperLauncher: "Wallpapers", clipboard: "Clipboard", settingOpen: "Settings" })

    readonly property var basicRows: Object.keys(root.short).map(id => {
        const hit = root.setup.basicRows.find(r => r.id === id)
        return hit ? { key: hit.key.replace("#", "1–0"), does: root.short[id], mark: root.setup.basicsActive ? "" : hit.state === "yours" ? "check" : hit.state === "taken" ? "block" : "" } : null
    }).filter(r => r !== null)

    readonly property var nebulaRows: Object.keys(root.wanted).map(a => {
        const hit = root.setup.defaults.find(d => d.action === a)
        return hit ? { key: hit.key, does: root.wanted[a], mark: !root.setup.keysActive && root.setup.conflicts.some(c => c.ours === a) ? "error" : "" } : null
    }).filter(r => r !== null)

    CustomText {
        id: title
        content: "Which shortcuts do you want?"
        size: 22
        weight: 600
    }

    Row {
        id: pair

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 16
            bottom: note.top
            bottomMargin: 12
        }
        spacing: 12

        SetupKeyCard {
            width: (pair.width - pair.spacing) / 2
            height: pair.height
            title: "Basics"
            rows: root.basicRows
            on: root.setup.basics || root.setup.basicsActive
            added: root.setup.basicsActive
            onToggled: on => root.setup.setBasics(on)
        }

        SetupKeyCard {
            width: (pair.width - pair.spacing) / 2
            height: pair.height
            title: "Nebula"
            rows: root.nebulaRows
            on: root.setup.keys || root.setup.keysActive
            added: root.setup.keysActive
            onToggled: on => root.setup.setKeys(on)
        }
    }

    CustomText {
        id: note

        anchors {
            left: parent.left
            right: parent.right
            bottom: go.top
            bottomMargin: 12
        }
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        content: root.clashes > 0 && root.setup.keys && !root.setup.keysActive
               ? (root.clashes === 1 ? "You already use one of Nebula's keys, and it would do both things."
                                     : "You already use " + root.clashes + " of Nebula's keys, and those would do both things.")
               : "Both bring more than this. Basics leave the keys you already use alone."
        size: 14
        weight: 400
        customColor: root.clashes > 0 && root.setup.keys && !root.setup.keysActive ? Colors.tertiary : Colors.surfaceVariantText
    }

    M3Button {
        id: go

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        size: "medium"
        variant: "filled"
        label: "Continue"
        onClicked: root.done()
    }
}
