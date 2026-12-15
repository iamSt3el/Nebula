import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    title: "Hyprland"

    M3ButtonGroup {
        visible: root.setup.installMode
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        Layout.topMargin: 4
        height: 36
        fillWidth: true
        textSize: 13
        iconSize: 16
        model: root.setup.hasLua
            ? [{ value: "keep", label: "Keep mine", icon: "description" }, { value: "starter", label: "Starter config", icon: "auto_awesome" }]
            : [{ value: "starter", label: "Starter config", icon: "auto_awesome" }]
        activeCheck: v => root.setup.hyprChoice === v
        onSegmentClicked: v => root.setup.hyprChoice = v
    }

    CustomText {
        visible: root.setup.installMode
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 4
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        content: !root.setup.probed ? "Looking at your config…"
               : root.setup.ownConfig ? "Adds environment, autostart and rules in hypr/nebula/ with one require line each. Your files stay as they are."
               : root.setup.hasLua ? "Copies a full hyprland.lua built from Hyprland's defaults. Your hypr folder is backed up first."
               : root.setup.confOnly ? "You only have hyprland.conf. Nebula needs Lua, so it adds a starter hyprland.lua next to it after a backup."
               : "No Hyprland config found, so Nebula copies in its starter config."
        size: 12
        weight: 400
        customColor: Colors.surfaceVariantText
    }

    SetupRow {
        kind: root.setup.keysOffered ? "switch" : "plain"
        icon: "keyboard"
        iconFill: 0
        iconColor: root.setup.keysOffered ? Colors.surfaceVariantText : Colors.primary
        label: "Nebula shortcuts"
        detail: !root.setup.keysOffered
                ? (root.setup.keysActive ? "Already on" : root.setup.installMode ? "In the starter config" : "Needs hyprland.lua")
                : root.setup.conflicts.length > 0 ? root.setup.conflicts.length + (root.setup.conflicts.length === 1 ? " clashes" : " clash") + " with yours" : "No clashes"
        detailColor: root.setup.keysOffered && root.setup.conflicts.length > 0 ? Colors.error : Colors.surfaceVariantText
        checked: root.setup.keys
        onToggled: on => root.setup.setKeys(on)
    }

    Flow {
        visible: root.setup.keysOffered && root.setup.conflicts.length > 0
        Layout.fillWidth: true
        Layout.bottomMargin: 2
        spacing: 6

        Repeater {
            model: root.setup.conflicts.slice(0, 4)

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: clash

                required property var modelData

                implicitHeight: 28
                implicitWidth: clashText.implicitWidth + 20
                radius: 8
                color: Colors.surfaceContainerHigh

                CustomText {
                    id: clashText

                    anchors.centerIn: parent
                    content: clash.modelData.key.replace("SUPER", "Super") + " · yours: " + clash.modelData.yours
                    size: 12
                    weight: 400
                    customColor: Colors.surfaceVariantText
                }
            }
        }
    }
}
