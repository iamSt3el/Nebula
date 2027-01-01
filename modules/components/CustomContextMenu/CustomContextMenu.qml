import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.modules.customComponents
import qs.modules.utils
import qs.modules.services
import qs.modules.settings

MenuBody {
    id: root

    property var appEntry: null
    readonly property string appId: root.appEntry?.appId ?? ""
    readonly property var desktopEntry: DesktopEntries.heuristicLookup(root.appId)
    readonly property var tops: Array.from(root.appEntry?.toplevels ?? [])
    readonly property int windowCount: root.tops.length
    readonly property bool pinned: ServiceApps.isPinnedById(root.appId)
    readonly property var hyprTops: {
        const all = Array.from(Hyprland.toplevels.values)
        return root.tops.map(t => all.find(h => h.wayland === t)).filter(h => !!h)
    }
    readonly property var workspaceIds: Array.from(new Set(root.hyprTops
        .map(h => h.workspace?.id ?? -1).filter(id => id > 0))).sort((a, b) => a - b)
    readonly property int currentWorkspace: {
        const f = root.hyprTops.find(h => h.wayland?.activated)
        return f?.workspace?.id ?? (root.workspaceIds[0] ?? -1)
    }
    readonly property int slotCount: Math.max(1, Math.min(5, parseInt(SettingsConfig.general?.workspaceCount ?? 5) || 5))
    readonly property bool canMinimize: Features.genie && root.tops.some(t => !ServiceGenie.isMinimized(t))

    implicitWidth: 240
    title: root.desktopEntry?.name ?? root.appId
    subtitle: root.windowCount > 0
        ? root.windowCount + " window" + (root.windowCount > 1 ? "s" : "")
            + (root.workspaceIds.length > 0
                ? " · workspace" + (root.workspaceIds.length > 1 ? "s " : " ") + root.workspaceIds.join(", ")
                : "")
        : "Not running"
    iconSource: IconUtil.themeIcon(root.desktopEntry?.icon, "image-missing")

    actions: [
        { icon: root.windowCount > 0 ? "add" : "play_arrow", tone: "primary",
          label: root.windowCount > 0 ? "New window" : "Open",
          run: () => ServiceApps.launch(root.appId) }
    ].concat(Array.from(root.desktopEntry?.actions ?? []).map(a => ({
        icon: "arrow_outward",
        label: a.name,
        run: () => ServiceApps.spawn(a.command, root.desktopEntry?.workingDirectory)
    }))).concat([
        { icon: "push_pin", fill: root.pinned ? 1 : 0, tone: "primary",
          label: root.pinned ? "Unpin from dock" : "Pin to dock",
          run: () => ServiceApps.togglePinById(root.appId) },
        { icon: "minimize", visible: root.canMinimize,
          label: root.windowCount > 1 ? "Minimize all" : "Minimize",
          run: () => { for (const t of root.tops) if (!ServiceGenie.isMinimized(t)) ServiceGenie.minimize(t) } },
        { icon: "cancel", tone: "error", visible: root.windowCount > 0,
          label: root.windowCount > 1 ? "Close all" : "Close",
          run: () => { for (const t of root.tops) t.close() } }
    ])

    footer: root.hyprTops.length > 0 ? workspaceFooter : null

    Component {
        id: workspaceFooter

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            implicitHeight: workspaceCol.implicitHeight + 20
            radius: 14
            color: Colors.surfaceContainerHigh

            Column {
                id: workspaceCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 8

                CustomText {
                    x: 2
                    content: root.windowCount > 1 ? "Move all to workspace" : "Move to workspace"
                    size: 11
                    customColor: Colors.outline
                }

                M3ButtonGroup {
                    width: parent.width
                    height: 32
                    fillWidth: true
                    textSize: 12
                    model: Array.from({ length: root.slotCount }, (_, i) => ({ value: i + 1, label: String(i + 1) }))
                    activeCheck: v => v === root.currentWorkspace
                    onSegmentClicked: v => {
                        const targets = root.hyprTops.slice()
                        for (const h of targets)
                            ServiceWorkspaces.moveWindowToWorkspace(h.address, v)
                        root.close()
                    }
                }
            }
        }
    }
}
