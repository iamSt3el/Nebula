import QtQuick
import qs.modules.utils
import qs.modules.settings

Item {
    id: root

    property Item hostBlock: null
    property var blockIds: []

    property bool lingering: root.visible
    readonly property bool moving: column.moving
    readonly property real broad: column.list.reduce((m, r) => r ? Math.max(m, r.fullW * Math.min(1, r.pc)) : m, 0)

    implicitWidth: root.broad + 24
    implicitHeight: column.lay.total + 24

    onMovingChanged: if (root.hostBlock) root.hostBlock.flowPanel("more", root.moving)
    Component.onCompleted: book.start()

    BarLaneModel {
        id: book
        role: "blockId"
        ids: root.blockIds
        flow: column
    }

    BarLane {
        id: column
        rep: rowRep
        gap: 8
        lingering: root.lingering
    }

    Item {
        id: shim
        visible: false
        readonly property bool vertical: false
        readonly property real barH: Appearance.size.barHeight
        readonly property real iconSize: 0
        readonly property real contentBox: 0
        readonly property real maxWidth: -1
        readonly property real fixedWidth: 0
        readonly property bool editing: false
        readonly property bool bottomEdge: false
        readonly property var editor: null
        readonly property Item frame: root.hostBlock ? root.hostBlock.frame : null
        readonly property string panelKind: root.hostBlock ? root.hostBlock.panelKind : ""

        function opener() {
            return root.hostBlock ? root.hostBlock.itemFor("more") : null
        }
        function openPanel(k, item) {
            if (root.hostBlock)
                root.hostBlock.openPanel(k, shim.opener())
        }
        function hoverOpen(k, item) {
        }
        function closePanel() {
            if (root.hostBlock)
                root.hostBlock.closePanel()
        }
        function openTrayOverflow(source, limit, clicked) {
            if (root.hostBlock)
                root.hostBlock.openTrayOverflow(shim.opener(), limit, true)
        }
        function openTrayMenu(trayItem, source) {
            if (root.hostBlock)
                root.hostBlock.openTrayMenu(trayItem, shim.opener())
        }
        function appMenu() {
        }
        function appEntered() {
        }
        function appExited() {
        }
    }

    Item {
        x: 12
        y: 12
        width: root.broad
        height: column.lay.total

        Repeater {
            id: rowRep
            model: book.cells

            delegate: BarMoreRow {
                flow: column
                proxy: shim
                lingering: root.lingering
                onGone: id => book.drop(id)
            }
        }
    }
}
