import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true

    readonly property string symbol: BarLayout.opt(root.itemId, "symbol") ?? "favorite"
    readonly property real size: BarLayout.opt(root.itemId, "size") ?? 18
    readonly property string role: BarLayout.opt(root.itemId, "role") ?? "primary"
    readonly property bool chip: BarLayout.opt(root.itemId, "chip") === true
    readonly property string action: BarLayout.opt(root.itemId, "action") ?? "none"
    readonly property bool clickable: root.action !== "none"
    readonly property bool opensPanel: root.clickable && root.action !== "lock"
    readonly property bool open: root.opensPanel && !!root.host && root.host.panelKind === root.action
    readonly property bool turns: ["expand_more", "keyboard_arrow_down", "expand_less", "keyboard_arrow_up"].indexOf(root.symbol) >= 0
    readonly property color tone: hov.containsMouse && root.clickable ? Colors.primaryContainerText : BarLayout.roleColor(root.role)
    readonly property string label: BarLayout.opt(root.itemId, "label") ?? ""
    readonly property bool labelled: root.label !== ""
    readonly property real plateH: root.size + 10
    readonly property real plateW: root.labelled ? glyphRow.implicitWidth + 22 : root.chip ? root.size + 14 : root.size + 10

    implicitWidth: root.chip || root.clickable || root.labelled ? root.plateW : root.size + 6
    implicitHeight: root.chip || root.clickable || root.labelled ? root.plateH : root.size

    Rectangle {
        anchors.centerIn: parent
        visible: root.chip || root.clickable
        width: root.plateW
        height: root.plateH
        radius: height / 2
        color: hov.containsMouse && root.clickable ? Colors.primaryContainer
             : root.chip ? Qt.alpha(BarLayout.roleColor(root.role), root.open ? 0.3 : 0.18)
             : Qt.alpha(Colors.primaryContainer, 0)
        Behavior on color { EffectsColorAnim {} }
    }

    Row {
        id: glyphRow
        anchors.centerIn: parent
        spacing: 7

        MaterialIconSymbol {
            anchors.verticalCenter: parent.verticalCenter
            content: root.symbol
            iconSize: root.size
            fill: root.labelled ? 1 : 0
            customColor: root.tone
            elide: Text.ElideNone
            rotation: root.turns && root.open ? 180 : 0
            Behavior on rotation { SpatialAnim { speed: "fast" } }
        }

        CustomText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.labelled
            content: root.label
            size: Math.max(11, Math.round(root.size * 0.68))
            weight: 700
            customColor: root.tone
        }
    }

    MouseArea {
        id: hov
        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.action === "lock")
                GlobalStates.lockRequested()
            else if (root.host)
                root.host.openPanel(root.action, root)
        }
    }

    CustomToolTip {
        content: ({ lock: "Lock", power: "Power menu", sound: "Sound", network: "Networks", bluetooth: "Bluetooth",
                    notifications: "Notifications", calendar: "Calendar", battery: "Battery", dashboard: "Dashboard",
                    musicSources: "Players", musicPoster: "Now playing", brightness: "Brightness", weather: "Weather" })[root.action] ?? ""
        visible: hov.containsMouse && root.clickable && !root.open && !root.labelled
    }
}
