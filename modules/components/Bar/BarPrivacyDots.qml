import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property real iconPx: 15
    property real arriveT: 1
    property bool lingering: false
    readonly property bool moving: flow.moving
    readonly property bool active: ServicePipewire.micInUse || ServicePipewire.screenShared
    readonly property string tip: {
        const parts = []
        if (ServicePipewire.micInUse)
            parts.push("Mic in use · " + ServicePipewire.micApps.join(", "))
        if (ServicePipewire.screenShared)
            parts.push("Screen is being shared")
        return parts.join("\n")
    }

    implicitWidth: flow.lay.total
    implicitHeight: Math.max(micRow.implicitHeight, shareRow.implicitHeight)

    BarLane {
        id: flow
        gap: 4
        ready: true
        lingering: root.lingering
        fixed: [micCell, shareCell]
    }

    BarLaneCell {
        id: micCell
        lane: flow
        order: 0
        height: root.height
        arriveT: root.arriveT
        fullW: 9 + root.iconPx
        wanted: ServicePipewire.micInUse

        Row {
            id: micRow
            anchors.centerIn: parent
            anchors.alignWhenCentered: micCell.growU === 1
            opacity: micCell.fade
            spacing: 3

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: Colors.tertiary
            }
            MaterialIconSymbol {
                anchors.verticalCenter: parent.verticalCenter
                content: "mic"
                iconSize: root.iconPx * micCell.iconGrow
                customColor: Colors.tertiary
            }
        }
    }

    BarLaneCell {
        id: shareCell
        lane: flow
        order: 1
        height: root.height
        arriveT: root.arriveT
        fullW: 9 + root.iconPx
        wanted: ServicePipewire.screenShared

        Row {
            id: shareRow
            anchors.centerIn: parent
            anchors.alignWhenCentered: shareCell.growU === 1
            opacity: shareCell.fade
            spacing: 3

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: Colors.primary
            }
            MaterialIconSymbol {
                anchors.verticalCenter: parent.verticalCenter
                content: "screen_share"
                iconSize: root.iconPx * shareCell.iconGrow
                customColor: Colors.primary
            }
        }
    }
}
