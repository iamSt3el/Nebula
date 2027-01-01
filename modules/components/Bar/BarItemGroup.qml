import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""

    readonly property var members: BarLayout.groupMembers(root.itemId).filter(i => Features.barItemOn(i))
    readonly property real gap: BarLayout.chipGap(root.itemId,
                                                  BarLayout.itemGap > 0 ? BarLayout.itemGap : 6)
    readonly property bool shown: root.shownCount > 0 || root.editing
    readonly property bool placeholder: root.shownCount === 0 && lane.standing === 0
    property real arriveT: 1
    property bool lingering: false
    readonly property bool dotMoving: lane.moving
    readonly property bool arriveOwn: lane.standing === 1
    readonly property var edgeCells: lane.list

    readonly property real setHeight: BarLayout.itemStyle(root.itemId, "minH", 0)
    readonly property real contentBox: root.setHeight > 0
        ? Math.max(12, root.setHeight - BarLayout.chipInset * 2) : 0

    readonly property real iconSize: 0
    readonly property bool editing: !!root.host && root.host.editing === true
    readonly property bool vertical: !!root.host && root.host.vertical === true
    readonly property bool verticalReady: true
    readonly property Item frame: root.host ? root.host.frame : null
    readonly property string panelKind: root.host ? root.host.panelKind : ""

    function hoverOpen(kind, item) {
        if (root.host)
            root.host.hoverOpen(kind, item)
    }

    function openPanel(kind, item) {
        if (root.host)
            root.host.openPanel(kind, item)
    }

    function closePanel() {
        if (root.host)
            root.host.closePanel()
    }

    function openTrayOverflow(source, limit, clicked) {
        if (root.host && root.host.openTrayOverflow)
            root.host.openTrayOverflow(source, limit, clicked)
    }

    function openTrayMenu(trayItem, source) {
        if (root.host && root.host.openTrayMenu)
            root.host.openTrayMenu(trayItem, source)
    }

    readonly property int shownCount: {
        let n = 0
        for (let i = 0; i < memberRep.count; i++) {
            const m = memberRep.itemAt(i)
            if (m && m.wanted)
                n++
        }
        return n
    }

    readonly property real length: lane.lay.total
    readonly property real cross: lane.list.reduce((m, c) => c ? Math.max(m, c.cross * Math.min(1, c.pc)) : m, 0)

    implicitWidth: Math.max(root.vertical ? root.cross : root.length, root.placeholder ? 34 : 0)
    implicitHeight: Math.max(root.vertical ? root.length : root.cross, root.placeholder ? 26 : 0)

    Component.onCompleted: book.start()

    BarLaneModel {
        id: book
        ids: root.members
        flow: lane
    }

    BarLane {
        id: lane
        rep: memberRep
        gap: root.gap
        lingering: root.lingering
        open: root.editing
    }

    Item {
        id: row
        anchors.centerIn: parent
        anchors.alignWhenCentered: !lane.moving
        width: root.vertical ? root.cross : root.length
        height: root.vertical ? root.length : root.cross

        Repeater {
            id: memberRep
            model: book.cells

            delegate: BarMemberCell {
                flow: lane
                host: root
                vertical: root.vertical
                crossSize: root.cross
                origin: ((root.vertical ? root.implicitHeight : root.implicitWidth) - root.length) / 2
                arriveT: root.arriveT
                lingering: root.lingering
                solo: root.arriveOwn
                onGone: id => book.drop(id)
            }
        }
    }

    MaterialIconSymbol {
        anchors.centerIn: parent
        visible: root.placeholder && (root.editing || root.lingering)
        content: "add_circle"
        iconSize: 16
        customColor: Colors.outline
        opacity: 0.6
    }
}
