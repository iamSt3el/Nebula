import QtQuick
import qs.modules.services
import qs.modules.customComponents

BarButtonItem {
    id: root

    icon: "space_dashboard"
    label: "Dashboard"
    tip: "Dashboard"
    active: !!root.host && root.host.panelKind === "dashboard"
    onActivated: if (root.host) root.host.openPanel("dashboard", root)

    readonly property Item chipItem: {
        const slot = root.parent ? root.parent.parent : null
        if (!slot)
            return null
        const kids = slot.children
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (c === root.parent || c.leanRadius === undefined || c.itemId !== root.itemId)
                continue
            const parts = c.children
            for (let j = 0; j < parts.length; j++) {
                if (parts[j].visible)
                    return parts[j]
            }
        }
        return null
    }

    HeroTag { key: root.chipItem && root.chipItem.visible ? "avatar" : "-"; item: root.chipItem; owner: root }
    HeroTag { key: "avatar"; item: root; owner: root }
}
