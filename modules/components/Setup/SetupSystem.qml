import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    title: "System"

    SetupRow {
        icon: !root.setup.probed ? "pending" : root.setup.hyprVersion === "" || root.setup.hyprOld ? "warning" : "check_circle"
        iconFill: 1
        iconColor: root.setup.probed && (root.setup.hyprVersion === "" || root.setup.hyprOld) ? Colors.error : Colors.primary
        label: "Hyprland"
        detail: !root.setup.probed ? "Checking…"
              : root.setup.hyprVersion === "" ? "Not found"
              : root.setup.hyprVersion + (root.setup.hasLua ? " · Lua" : root.setup.confOnly ? " · .conf only" : "")
        detailColor: root.setup.hyprOld ? Colors.error : Colors.surfaceVariantText
    }

    SetupRow {
        visible: root.setup.installMode
        icon: root.setup.aurHelper !== "" ? "check_circle" : "download"
        iconFill: 1
        iconColor: Colors.primary
        label: "AUR helper"
        detail: root.setup.aurHelper !== "" ? root.setup.aurHelper : "yay-bin gets installed"
    }

    SetupRow {
        icon: "hard_drive"
        label: "Free space"
        detail: root.setup.freeSpace !== "" ? root.setup.freeSpace : "…"
    }

    SetupRow {
        visible: !root.setup.installMode
        icon: "folder"
        label: "Nebula"
        detail: root.setup.shellDir.replace(root.setup.home, "~")
    }

    SetupRow {
        visible: root.setup.installMode
        kind: "switch"
        icon: "inventory_2"
        label: "Back up ~/.config first"
        detail: root.setup.configSize
        checked: root.setup.backup
        onToggled: on => root.setup.backup = on
    }

    SetupRow {
        kind: "switch"
        icon: "login"
        label: "Nebula login screen"
        detail: root.setup.loginDetail
        detailColor: root.setup.otherDm && !root.setup.hasLogin ? Colors.error : Colors.surfaceVariantText
        enabled: root.setup.probed
        checked: root.setup.login
        onToggled: on => root.setup.login = on
    }

    SetupRow {
        visible: root.setup.installMode
        kind: "switch"
        icon: "system_update_alt"
        label: "Update the system first"
        detail: root.setup.hyprOld ? "Hyprland needs 0.56" : ""
        detailColor: Colors.error
        enabled: !root.setup.hyprOld
        checked: root.setup.updateNeeded
        onToggled: on => root.setup.sysUpdate = on
    }
}
