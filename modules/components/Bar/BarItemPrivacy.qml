import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool plateless: BarLayout.chipHovers(root.itemId, 0, 0)
    readonly property bool shown: dots.active
    readonly property bool arriveOwn: true
    readonly property bool dotMoving: dots.moving
    property real arriveT: 1
    property bool lingering: false

    implicitWidth: dots.implicitWidth + root.implicitHeight - dots.iconPx
    implicitHeight: 24
    radius: height / 2
    color: "transparent"

    BarHold {
        id: hold
        host: root.host
        grow: root.arriveT
        size: root.implicitWidth
    }

    BarFace {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        grow: root.arriveT
        color: root.plateless ? "transparent" : Colors.surfaceContainer
    }

    BarPrivacyDots {
        id: dots
        anchors.centerIn: parent
        anchors.alignWhenCentered: !dots.moving
        arriveT: root.arriveT
        lingering: root.lingering
        opacity: hold.narrow ? 1 : hold.fade
    }

    MouseArea {
        id: hov
        anchors.fill: parent
        hoverEnabled: true
    }

    CustomToolTip {
        content: dots.tip
        visible: hov.containsMouse && dots.tip !== ""
    }
}
