import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

BarButtonItem {
    id: root

    defaultIcon: 18
    defaultPlate: 28

    readonly property bool segmented: BarLayout.opt(root.itemId, "glyph") === "segmented"
    readonly property bool wired: ServiceNetwork.connectionType === "ethernet"
    readonly property real strength: (ServiceNetwork.connectedNetwork?.signalStrength ?? 0)

    icon: ServiceNetwork.icon
    on: ServiceNetwork.isConnected
    label: root.tile ? (root.wired ? "Ethernet" : "Wi-Fi") : (ServiceNetwork.connectionLabel.length > 0 ? ServiceNetwork.connectionLabel : "Offline")
    sub: ServiceNetwork.isConnected ? (root.wired ? ServiceNetwork.activeInterface : ServiceNetwork.currentSSID) : "Not connected"
    tip: ServiceNetwork.connectionLabel.length > 0 ? ServiceNetwork.connectionLabel : "No network"
    detail: root.wired ? "Wired · " + ServiceNetwork.activeInterface
          : ServiceNetwork.connectedNetwork ? "Signal " + Math.round(root.strength * 100) + "% · click for networks"
          : "Click to pick a network"
    tipHidden: !!root.host && root.host.panelKind === "network"
    glyph: root.segmented && ServiceNetwork.connectedNetwork && !root.wired ? segComp : null
    onActivated: if (root.host) root.host.openPanel("network", root)

    Component {
        id: segComp
        WifiGlyph {
            size: Math.round(root.iconPx * 1.05)
            strength: root.strength
            color: root.ink
        }
    }
}
