import QtQuick
import qs.modules.customComponents
import qs.modules.services
import qs.modules.settings
import qs.modules.utils

Item {
    id: root

    property real iconPx: 18
    property real plate: 30
    property int limit: -1
    property real spacing: 2
    property bool vertical: false
    property real lean: 0
    property real leanRadius: -1
    property Item heroOwner: null
    property real arriveT: 1
    property bool lingering: false

    readonly property var live: ServiceSystemTray.items ? ServiceSystemTray.items.values : []
    readonly property bool overflowing: root.limit >= 0 && root.live.length > root.limit
    readonly property int hiddenCount: root.overflowing ? root.live.length - root.limit : 0
    readonly property var front: (root.overflowing ? root.live.slice(0, root.limit) : root.live.slice()).filter(t => !!t)
    readonly property real length: row.lay.total
    readonly property bool moving: row.moving

    signal menuRequested(var trayItem, Item source)
    signal overflowHovered(Item source)
    signal overflowClicked(Item source)

    implicitWidth: root.vertical ? root.plate : root.length
    implicitHeight: root.vertical ? root.length : root.plate

    Component.onCompleted: book.start()

    TrayKeys {
        id: book
        front: root.front
        lane: row
    }

    BarLane {
        id: row
        rep: spots
        tail: more
        gap: root.spacing
        lingering: root.lingering
    }

    GlideHover {
        id: trayGlide
        track: root.length + root.plate
        enabledGlide: Settings.hoverGlide && !GlobalStates.barEditMode
        lean: root.lean
        leanRadius: root.leanRadius
        leanVertical: root.vertical
    }

    Repeater {
        id: spots
        model: book.cells

        delegate: Item {
            id: spot

            required property string key
            required property int index
            required property bool leaving

            readonly property bool wanted: !spot.leaving
            readonly property BarDot dot: BarDot {
                onEmptied: if (spot.leaving) book.drop(spot.key)
            }
            readonly property real pc: Math.max(0, spot.dot.room)
            readonly property real fullW: root.plate
            readonly property real span: spot.fullW * spot.pc
            readonly property bool arriving: spot.dot.room !== 1 || spot.dot.shape !== 1
            readonly property real along: row.lay.xs[spot.index] ?? 0

            onWantedChanged: row.follow(spot)
            Component.onCompleted: row.follow(spot)

            visible: spot.pc > 0.001
            x: root.vertical ? 0 : spot.along
            y: root.vertical ? spot.along : 0
            width: root.vertical ? root.plate : spot.span
            height: root.vertical ? spot.span : root.plate

            TrayCell {
                anchors.centerIn: parent
                anchors.alignWhenCentered: !row.moving
                tray: spot.leaving ? null : book.itemOf(spot.key)
                iconPx: root.iconPx
                plate: root.plate
                iconGrow: 0.55 + 0.45 * Math.min(1.04, Math.max(0, spot.dot.shape) * root.arriveT)
                opacity: spot.dot.fade(Math.max(0, spot.dot.shape), true)
                glide: trayGlide
                heroOwner: root.heroOwner
                onMenuRequested: (it, src) => root.menuRequested(it, src)
            }
        }
    }

    Item {
        id: more

        property int count: 0
        readonly property bool wanted: root.overflowing
        readonly property BarDot dot: BarDot {}
        readonly property real pc: Math.max(0, more.dot.room)
        readonly property real fullW: root.vertical ? root.plate : Math.max(root.plate, moreText.implicitWidth + 12)
        readonly property real span: more.fullW * more.pc
        readonly property real along: row.lay.xs[spots.count] ?? 0
        readonly property real grow: Math.max(0, more.dot.shape) * root.arriveT

        function note() {
            if (root.hiddenCount > 0)
                more.count = root.hiddenCount
        }

        onWantedChanged: row.follow(more)
        Component.onCompleted: {
            more.note()
            row.follow(more)
        }
        Connections {
            target: root
            function onHiddenCountChanged() { more.note() }
        }

        visible: more.pc > 0.001
        x: root.vertical ? 0 : more.along
        y: root.vertical ? more.along : 0
        width: root.vertical ? root.plate : more.span
        height: root.vertical ? more.span : root.plate

        Rectangle {
            id: moreChip
            readonly property real wide: Math.max(root.plate, moreText.implicitWidth + 12)
            anchors.centerIn: parent
            anchors.alignWhenCentered: !row.moving
            width: moreChip.wide * more.grow
            height: Math.min(root.plate, width)
            radius: root.plate / 2
            color: moreArea.containsMouse ? Colors.primaryContainer : Colors.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: 150 } }

            CustomText {
                id: moreText
                anchors.centerIn: parent
                opacity: more.dot.fade(more.grow, false)
                content: "+" + more.count
                size: 11
                weight: 700
                customColor: moreArea.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
            }

            MouseArea {
                id: moreArea
                anchors.fill: parent
                enabled: root.overflowing
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: if (containsMouse) root.overflowHovered(moreChip)
                onClicked: root.overflowClicked(moreChip)
            }
        }
    }
}
