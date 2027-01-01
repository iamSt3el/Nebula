import QtQuick

StageDropdownRow {
    id: deviceRow

    property var devices: []
    property var selected: null
    signal chosen(var node)

    readonly property var names: {
        const seen = {}
        return deviceRow.devices.map(d => {
            const n = d.description || d.name || "Unknown"
            seen[n] = (seen[n] ?? 0) + 1
            return seen[n] > 1 ? n + " " + seen[n] : n
        })
    }

    subtitle: deviceRow.devices.length === 0 ? "No devices"
        : deviceRow.devices.length === 1 ? "1 device" : deviceRow.devices.length + " devices"
    dropdownWidth: 280
    options: deviceRow.names
    current: deviceRow.names[deviceRow.devices.indexOf(deviceRow.selected)] ?? ""
    onPicked: name => {
        const node = deviceRow.devices[deviceRow.names.indexOf(name)]
        if (node)
            deviceRow.chosen(node)
    }
}
