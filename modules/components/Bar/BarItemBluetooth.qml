import QtQuick
import qs.modules.services

BarButtonItem {
    id: root

    defaultIcon: 18
    defaultPlate: 28

    icon: ServiceBluetooth.state ? (ServiceBluetooth.connectedDevices > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
    on: ServiceBluetooth.state
    label: "Bluetooth"
    sub: !ServiceBluetooth.state ? "Off" : ServiceBluetooth.connectedDevices > 0 ? ServiceBluetooth.connectedDevices + " connected" : "On"
    tip: ServiceBluetooth.state ? ServiceBluetooth.connectedDevices + " connected" : "Bluetooth off"
    detail: "Click to manage devices"
    tipHidden: !!root.host && root.host.panelKind === "bluetooth"
    onActivated: if (root.host) root.host.openPanel("bluetooth", root)
}
