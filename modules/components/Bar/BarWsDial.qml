import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: dial

    property Item owner: null

    readonly property var ids: dial.owner ? dial.owner.wsIds : []
    readonly property int count: dial.ids.length
    readonly property int activeId: dial.owner ? dial.owner.activeWsId : -1
    readonly property real k: dial.owner ? dial.owner.k : 1

    implicitHeight: 32 * dial.k

    function go(id, ws) {
        if (dial.owner)
            dial.owner.focusWs(id, ws)
    }

    readonly property real a0: 135
    readonly property real a1: 405
    readonly property int activeIndex: Math.max(0, dial.ids.indexOf(dial.activeId))
    implicitWidth: 44 * dial.k + label.implicitWidth + 6 * dial.k

    function ang(i) { return dial.a0 + (dial.a1 - dial.a0) * i / Math.max(1, dial.count - 1) }

    function step(d) {
        const n = dial.count
        if (n === 0)
            return
        const next = dial.ids[(dial.activeIndex + d + n) % n]
        dial.go(next, ServiceWorkspaces.getWorkspace(next))
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        x: 3 * dial.k
        y: 3 * dial.k
        width: 26 * dial.k
        height: 26 * dial.k
        radius: 13 * dial.k
        color: Colors.surfaceContainerHigh
    }

    Repeater {
        model: dial.ids
        delegate: Item {
            id: tick
            required property int modelData
            required property int index
            readonly property var ws: ServiceWorkspaces.getWorkspace(tick.modelData)
            readonly property bool perMonitor: !!dial.owner && dial.owner.perMonitorMode
            readonly property bool onOther: tick.perMonitor && !!tick.ws && !!tick.ws.monitor
                && tick.ws.monitor.name !== dial.owner.screenName
            readonly property bool occupied: !!tick.ws && !tick.onOther
            readonly property bool active: !!dial.owner && !tick.onOther
                && (tick.perMonitor ? tick.modelData === dial.activeId : (!!tick.ws && tick.ws.active))

            x: 16 * dial.k
            y: 16 * dial.k
            rotation: dial.ang(tick.index)

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                x: 15 * dial.k
                y: -1 * dial.k
                width: 3.5 * dial.k
                height: 2 * dial.k
                radius: 1 * dial.k
                color: tick.active ? Colors.primary : tick.occupied ? Colors.secondary : Colors.outlineVariant
                opacity: tick.active || !tick.occupied ? 1 : 0.8
            }
        }
    }

    Item {
        x: 16 * dial.k
        y: 16 * dial.k
        rotation: dial.ang(dial.activeIndex)
        Behavior on rotation { SpatialAnim {} }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: -1.5 * dial.k
            y: -1.5 * dial.k
            width: 12 * dial.k
            height: 3 * dial.k
            radius: 1.5 * dial.k
            color: Colors.primary
        }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        x: 12.8 * dial.k
        y: 12.8 * dial.k
        width: 6.4 * dial.k
        height: 6.4 * dial.k
        radius: 3.2 * dial.k
        color: Colors.primary
    }

    Row {
        id: label
        x: 38 * dial.k
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4 * dial.k

        CustomText {
            anchors.verticalCenter: parent.verticalCenter
            content: dial.activeId > 0 ? dial.activeId : "–"
            size: Math.round(16 * dial.k)
            weight: 800
            font.features: { "tnum": 1 }
        }
        CustomText {
            anchors.verticalCenter: parent.verticalCenter
            content: "/ " + dial.count
            size: Math.round(10 * dial.k)
            weight: 500
            customColor: Colors.outline
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => dial.step(mouse.button === Qt.RightButton ? -1 : 1)
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (d !== 0)
                dial.step(d > 0 ? -1 : 1)
        }
    }
}
