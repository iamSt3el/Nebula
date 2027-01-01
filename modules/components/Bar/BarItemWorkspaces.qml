import Quickshell.Hyprland
import QtQuick
import qs.modules.settings

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true

    readonly property int wsCount: SettingsConfig.general.workspaceCount ?? 5
    readonly property bool wsNumbers: SettingsConfig.general.showWorkspaceNumbers ?? false
    readonly property bool perMonitorMode: SettingsConfig.general.perMonitorWorkspaces ?? false

    readonly property int otherOccupied: {
        if (!perMonitorMode) return 0
        var count = 0
        var vals = Hyprland.workspaces.values
        for (var i = 0; i < vals.length; i++) {
            if (vals[i].monitor?.name !== layout.screen.name) count++
        }
        return count
    }

    readonly property var thisMonitor: {
        var mons = Hyprland.monitors?.values ?? []
        for (var i = 0; i < mons.length; i++) {
            if (mons[i].name === layout.screen.name) return mons[i]
        }
        return null
    }

    readonly property int activeWsId: thisMonitor?.activeWorkspace?.id ?? -1

    readonly property bool otherFocused: perMonitorMode
        && (Hyprland.focusedMonitor?.name ?? layout.screen.name) !== layout.screen.name

    readonly property int monitorCount: Hyprland.monitors?.values?.length ?? 1
    readonly property bool showOtherIndicator: perMonitorMode && monitorCount > 1

    readonly property string style: {
        const s = BarLayout.opt(root.itemId, "style") ?? "pill"
        return root.retiredStyles.indexOf(s) >= 0 ? "pill" : s
    }
    readonly property var retiredStyles: ["kanji", "lanterns", "house", "stars", "map"]
    readonly property string screenName: layout.screen.name
    readonly property real screenW: layout.screen.width
    readonly property real screenH: layout.screen.height
    readonly property bool hideEmpty: root.style === "nav"
        || (root.style !== "dial" && root.style !== "ring" && BarLayout.opt(root.itemId, "hideEmpty") === true)

    readonly property real sizePct: BarLayout.opt(root.itemId, "size") ?? 100
    readonly property real room: root.host && root.host.barH > 0 ? (root.host.barH - 4) / 30 : 1
    readonly property real k: Math.max(1, Math.min(root.sizePct / 100, root.room))

    readonly property bool vertical: !!root.host && root.host.vertical === true
    readonly property bool verticalReady: root.vertical
    readonly property real edgeHug: face.item ? face.item.hug : 0

    Component.onCompleted: GlobalStates.registerWsItem(root)
    Component.onDestruction: GlobalStates.unregisterWsItem(root)
    onWidthChanged: GlobalStates.dockIconsVersion++
    onHeightChanged: GlobalStates.dockIconsVersion++

    implicitWidth: face.item ? face.item.implicitWidth : 0
    implicitHeight: face.item ? face.item.implicitHeight : 30 * root.k

    function focusWs(id, ws) {
        if (ws)
            ws.activate()
        else
            Hyprland.dispatch(`hl.dsp.focus({ workspace = '${id}' })`)
    }

    MouseArea {
        anchors.fill: parent
        z: 10
        acceptedButtons: Qt.RightButton
        onClicked: if (root.host) root.host.openPanel("wsDial", root)
        onWheel: wheel => wsTrack.wheel(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x)
    }

    BarWsTrack {
        id: wsTrack
        owner: root
        hideEmpty: root.hideEmpty
        needsApps: root.style === "pill" || root.style === "ring" || root.style === "nav"
    }

    Loader {
        id: face
        anchors.centerIn: parent
        sourceComponent: {
            switch (root.style) {
            case "shapes":     return shapesComp
            case "worm":       return wormComp
            case "goo":        return gooComp
            case "bounce":     return bounceComp
            case "connected":  return connectedComp
            case "slider":     return sliderComp
            case "wavy":       return wavyComp
            case "morph":      return morphComp
            case "numbers":    return numbersComp
            case "dial":       return dialComp
            case "ring":       return ringComp
            case "viewfinder": return viewfinderComp
            case "nav":        return navComp
            }
            return pillComp
        }
    }

    Component { id: pillComp; BarWsPill { owner: root; track: wsTrack } }
    Component { id: shapesComp; BarWsShapes { owner: root; track: wsTrack } }
    Component { id: wormComp; BarWsWorm { owner: root; track: wsTrack } }
    Component { id: gooComp; BarWsGoo { owner: root; track: wsTrack } }
    Component { id: bounceComp; BarWsBounce { owner: root; track: wsTrack } }
    Component { id: connectedComp; BarWsConnected { owner: root; track: wsTrack } }
    Component { id: sliderComp; BarWsSlider { owner: root; track: wsTrack } }
    Component { id: wavyComp; BarWsWavy { owner: root; track: wsTrack } }
    Component { id: morphComp; BarWsMorph { owner: root; track: wsTrack } }
    Component { id: numbersComp; BarWsNumbers { owner: root; track: wsTrack } }
    Component { id: dialComp; BarWsDial { owner: root; track: wsTrack } }
    Component { id: ringComp; BarWsRing { owner: root; track: wsTrack } }
    Component { id: viewfinderComp; BarWsViewfinder { owner: root; track: wsTrack } }
    Component { id: navComp; BarWsNav { owner: root; track: wsTrack } }
}
