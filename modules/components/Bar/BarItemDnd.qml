import QtQuick
import qs.modules.services

BarButtonItem {
    id: root

    readonly property bool dndOn: ServiceNotification.dnd

    icon: root.dndOn ? "do_not_disturb_on" : "do_not_disturb_off"
    active: root.dndOn
    label: "Do not disturb"
    tip: root.dndOn ? "Do not disturb on" : "Do not disturb off"
    onActivated: ServiceNotification.setDnd(!root.dndOn, 0)
}
