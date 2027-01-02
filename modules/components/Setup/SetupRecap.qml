import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup
    property var asked: []
    property string pictureName: ""
    property bool locked: false
    property bool ready: false
    property bool waiting: false
    property bool review: false
    property bool changed: false
    property bool applied: false

    signal edit(string what)

    readonly property string terminal: {
        const on = [root.setup.kitty ? "kitty" : "", root.setup.starship ? "Starship" : "", root.setup.greeter ? "the greeting" : ""].filter(t => t !== "")
        if (on.length === 0)
            return "Your terminal stays as it is"
        return "Nebula's look for " + (on.length > 1 ? on.slice(0, -1).join(", ") + " and " + on[on.length - 1] : on[0])
    }

    readonly property string shortcuts: {
        if (!root.setup.ownConfig)
            return "Nebula's Hyprland config and shortcuts"
        if (root.setup.keys === "nebula")
            return "Nebula's shortcuts, yours are paused"
        if (root.setup.keys === "both")
            return "Your shortcuts and Nebula's"
        return root.setup.keysInConfig ? "Your own shortcuts" : "Only your own shortcuts"
    }

    CustomText {
        id: title
        content: root.review ? (root.applied ? "This is what you have" : root.changed ? "What you get" : "What you have now") : root.ready ? "This is what you get" : "That's everything"
        size: 22
        weight: 600
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 12
        }

        Repeater {
            model: [
                { what: "picture", icon: "image", text: root.pictureName },
                { what: "shade", icon: root.setup.mode === "light" ? "light_mode" : "dark_mode", text: root.setup.mode === "light" ? "Light colours" : "Dark colours" },
                { what: "place", icon: "partly_cloudy_day", text: !root.setup.asksPlace ? "Weather for your coordinates file" : root.setup.place !== "" ? "Weather for " + root.setup.place : "No weather location yet" },
                { what: "keys", icon: "keyboard", text: root.shortcuts },
                { what: "login", icon: "login", text: root.setup.login || root.setup.hasLogin ? "Nebula's login screen" : root.setup.otherDm ? root.setup.dmName + " stays your login screen" : "Your login stays as it is" },
                { what: "terminal", icon: "terminal", text: root.terminal }
            ]

            Item {
                id: line

                required property var modelData
                width: parent.width
                height: 42

                MaterialIconSymbol {
                    id: mark
                    anchors.verticalCenter: parent.verticalCenter
                    content: line.modelData.icon
                    iconSize: 24
                    customColor: Colors.primary
                }

                CustomText {
                    anchors {
                        left: mark.right
                        leftMargin: 14
                        right: act.left
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    content: line.modelData.text
                    size: 16
                    weight: 400
                }

                Item {
                    id: act

                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: line.modelData.what === "terminal" ? 46 : change.width
                    height: 40
                    visible: !root.locked

                    M3Button {
                        id: change
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.asked.indexOf(line.modelData.what) >= 0
                        size: "small"
                        variant: "text"
                        label: "Change"
                        onClicked: root.edit(line.modelData.what)
                    }

                    CustomToogle {
                        anchors.centerIn: parent
                        visible: line.modelData.what === "terminal"
                        width: 46
                        height: 28
                        isToggleOn: root.setup.terminalOn
                        showIcons: false
                        onToggled: on => root.setup.setTerminal(on)
                    }
                }
            }
        }
    }

    CustomText {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.15
        content: root.review ? (root.locked ? "" : root.setup.ownTerminal && root.setup.terminalOn ? "Your own terminal files are backed up first. Nothing changes until you press Apply." : "Nothing changes until you press Apply.")
               : root.ready ? "All of it can be changed later in Settings. Log out and back in once, so your new groups and shell settings apply."
               : root.waiting ? "Press Finish and Nebula sets these up. It takes a few seconds."
               : root.setup.ownTerminal && root.setup.terminalOn ? "Your own terminal files are backed up first. You can hide this window, it comes back when Nebula is ready."
               : "You can hide this window. It comes back when Nebula is ready."
        size: 14
        weight: 400
        customColor: Colors.surfaceVariantText
    }
}
