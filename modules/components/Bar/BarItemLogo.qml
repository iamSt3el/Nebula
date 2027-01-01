import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.LockScreen

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true

    readonly property string look: BarLayout.opt(root.itemId, "look") ?? "chip"
    readonly property real size: BarLayout.opt(root.itemId, "size") ?? 20
    readonly property string role: BarLayout.opt(root.itemId, "role") ?? "primary"
    readonly property string action: BarLayout.opt(root.itemId, "action") ?? "launcher"
    readonly property bool clickable: root.action !== "none"
    readonly property bool hot: area.containsMouse && root.clickable
    readonly property color tone: BarLayout.roleColor(root.role)
    readonly property color onTone: {
        switch (root.role) {
        case "secondary":   return Colors.secondaryText
        case "tertiary":    return Colors.tertiaryText
        case "outline":
        case "surfaceText": return Colors.surface
        }
        return Colors.primaryText
    }

    readonly property real box: root.look === "plain" ? root.size + 6 : root.size + 12
    readonly property bool active: {
        switch (root.action) {
        case "power":
        case "dashboard": return !!root.host && root.host.panelKind === root.action
        case "launcher":  return GlobalStates.appLauncherOpen
        case "overview":  return GlobalStates.overviewOpen
        case "settings":  return GlobalStates.settingsOpen
        }
        return false
    }

    implicitWidth: root.box
    implicitHeight: root.box

    function trigger() {
        switch (root.action) {
        case "power":
        case "dashboard":
            if (root.host) root.host.openPanel(root.action, root)
            break
        case "launcher":
            GlobalStates.appLauncherOpen = !GlobalStates.appLauncherOpen
            break
        case "overview":
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen
            break
        case "settings":
            GlobalStates.settingsOpen = !GlobalStates.settingsOpen
            break
        }
    }

    Rectangle {
        anchors.centerIn: parent
        visible: root.look !== "plain" && root.look !== "avatar"
        width: root.box
        height: root.box
        radius: root.hot || root.active ? root.box * 0.32 : root.box / 2
        color: root.look === "filled" ? (root.hot ? Qt.lighter(root.tone, 1.08) : root.tone)
             : root.look === "chip" ? Qt.alpha(root.tone, root.hot || root.active ? 0.28 : 0.16)
             : "transparent"
        border.width: root.look === "ring" ? 1.5 : 0
        border.color: Qt.alpha(root.tone, root.hot || root.active ? 0.9 : 0.55)
        Behavior on radius { SpatialAnim { speed: "fast" } }
        Behavior on color { EffectsColorAnim { speed: "fast" } }
    }

    LockShapeImage {
        anchors.centerIn: parent
        visible: root.look === "avatar"
        width: root.box
        height: root.box
        source: root.look === "avatar" ? (SettingsConfig.general.profile ?? "") : ""
        shapeName: "circle"
        sourceSize: 96
    }

    NebulaLogo {
        id: logo
        anchors.centerIn: parent
        visible: root.look !== "avatar"
        width: root.size
        height: root.size
        color: root.look === "filled" ? root.onTone : root.tone
        coreColor: root.look === "filled" ? root.onTone : root.role === "tertiary" ? Colors.primary : Colors.tertiary
        lightColor: root.look === "filled" ? Qt.tint(root.onTone, Qt.alpha(root.tone, 0.6)) : logo.coreColor
        hot: root.hot
    }

    Connections {
        target: ServiceUpdates
        function onFound() {
            logo.play("signal")
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            logo.play("turn")
            root.trigger()
        }
    }

    CustomToolTip {
        content: {
            switch (root.action) {
            case "power":     return "Power menu"
            case "launcher":  return "Apps"
            case "dashboard": return "Dashboard"
            case "overview":  return "Overview"
            case "settings":  return "Nebula settings"
            }
            return "Nebula"
        }
        visible: area.containsMouse && root.clickable
    }
}
