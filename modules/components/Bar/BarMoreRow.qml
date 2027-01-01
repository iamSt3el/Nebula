import QtQuick
import qs.modules.utils

Item {
    id: row

    required property string blockId
    required property int index
    required property bool leaving
    required property BarLane flow
    required property Item proxy
    property bool lingering: false

    signal gone(string id)

    readonly property var info: BarLayout.blockById(row.blockId)
    property var items: []
    readonly property int shownCount: {
        let n = 0
        for (const c of lane.list)
            if (c && c.wanted)
                n++
        return n
    }

    readonly property bool wanted: !row.leaving && row.shownCount > 0
    readonly property BarDot dot: BarDot {
        onEmptied: if (row.leaving) row.gone(row.blockId)
    }
    readonly property real pc: Math.max(0, row.dot.room)
    readonly property real fullW: lane.lay.total + 16
    readonly property real fullH: row.proxy.barH
    readonly property real span: row.fullH * row.pc
    readonly property bool innerMoving: lane.moving
    readonly property real growU: Math.max(0, row.dot.shape)

    onInfoChanged: row.read()
    onLeavingChanged: row.read()
    onWantedChanged: row.flow.follow(row)
    Component.onCompleted: {
        row.read()
        book.start()
        row.flow.follow(row)
    }

    function read() {
        if (row.info && !row.leaving)
            row.items = row.info.items
    }

    visible: row.pc > 0.001
    y: row.flow.lay.xs[row.index] ?? 0
    width: row.fullW
    height: row.span

    BarLaneModel {
        id: book
        ids: row.items
        flow: lane
    }

    BarLane {
        id: lane
        rep: memberRep
        gap: BarLayout.itemGap
        lingering: row.lingering && row.pc > 0.001
    }

    Item {
        anchors.centerIn: parent
        anchors.alignWhenCentered: !row.flow.moving
        width: row.fullW
        height: row.fullH
        enabled: !row.leaving

        BarFace {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            grow: row.growU
            height: Math.min(row.fullH, row.span, width * Math.max(1, row.fullH / row.fullW))
            color: Colors.surfaceContainerHigh
        }

        Item {
            x: 8
            width: lane.lay.total
            height: parent.height
            opacity: row.dot.fade(row.growU, row.fullW <= row.fullH + 1)

            Repeater {
                id: memberRep
                model: book.cells

                delegate: BarMemberCell {
                    flow: lane
                    host: row.proxy
                    crossSize: row.fullH
                    lingering: lane.lingering
                    onGone: id => book.drop(id)
                }
            }
        }
    }
}
