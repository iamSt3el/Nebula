import QtQuick
import qs.modules.utils
import qs.modules.services

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool iconSizable: true
    readonly property real box: BarLayout.boxFor(root.itemId, root.host)
    readonly property real iconPx: BarLayout.iconPxFor(root.itemId, root.box, 18)
    readonly property real plate: BarLayout.platePxFor(root.box, root.iconPx, 18, 30)
    readonly property bool shown: ServiceSystemTray.active
    readonly property int limit: BarLayout.opt(root.itemId, "visible") ?? 3
    readonly property bool vertical: !!root.host && root.host.vertical === true
    readonly property bool verticalReady: true
    property real arriveT: 1
    property bool lingering: false
    readonly property real edgePlate: root.plate
    readonly property bool dotMoving: row.moving

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    BarTrayRow {
        id: row
        anchors.centerIn: parent
        anchors.alignWhenCentered: !row.moving
        vertical: root.vertical
        iconPx: root.iconPx
        plate: root.plate
        limit: root.limit
        lean: root.host ? (root.host.lean ?? 0) : 0
        leanRadius: root.host ? (root.host.pillRadius ?? -1) : -1
        heroOwner: root
        arriveT: root.arriveT
        lingering: root.lingering
        onOverflowHovered: src => {
            if (root.host && root.host.openTrayOverflow)
                root.host.openTrayOverflow(src, root.limit, false)
        }
        onOverflowClicked: src => {
            if (root.host && root.host.openTrayOverflow)
                root.host.openTrayOverflow(src, root.limit, true)
        }
        onMenuRequested: (it, src) => {
            if (root.host && root.host.openTrayMenu)
                root.host.openTrayMenu(it, src)
        }
    }
}
