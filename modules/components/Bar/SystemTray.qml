import QtQuick
import qs.modules.customComponents
import qs.modules.services
import qs.modules.settings

Item {
    id: root

    property real iconPx: 18
    property real plate: 30
    property int offset: 0
    property int columns: 6
    property real spacing: 2
    property bool lingering: root.visible

    readonly property var live: ServiceSystemTray.items ? ServiceSystemTray.items.values : []
    readonly property real step: root.plate + root.spacing
    readonly property bool moving: flow.moving
    readonly property var lay: {
        const seats = []
        let at = 0
        let over = 0
        for (const c of flow.list) {
            const pc = c ? c.pc : 0
            seats.push({ at: at, over: over })
            at += Math.min(1, pc)
            over += Math.max(0, pc - 1)
        }
        const n = Math.max(1, at)
        const full = Math.max(0, Math.ceil(n / root.columns - 0.0001) - 1)
        return { seats: seats, cols: Math.min(root.columns, n),
                 rows: full === 0 ? 1 : full + Math.min(1, n - full * root.columns) }
    }

    signal menuRequested(var trayItem, Item source)
    signal activated

    implicitWidth: root.lay.cols * root.step - root.spacing
    implicitHeight: root.lay.rows * root.step - root.spacing

    Component.onCompleted: book.start()

    TrayKeys {
        id: book
        front: root.live.slice(root.offset).filter(t => !!t)
        lane: flow
    }

    BarLane {
        id: flow
        rep: spots
        lingering: root.lingering
    }

    GlideHover {
        id: trayGlide
        track: root.width + root.height + root.offset
        enabledGlide: Settings.hoverGlide && !GlobalStates.barEditMode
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
            readonly property real span: spot.pc

            readonly property var seat: root.lay.seats[spot.index] ?? { at: 0, over: 0 }
            readonly property int from: Math.floor(spot.seat.at + 0.0001)
            readonly property real pushed: Math.max(0, spot.seat.at - spot.from)
            readonly property bool turning: spot.pushed > 0.0001 && spot.from % root.columns === root.columns - 1
            readonly property int now: spot.turning && spot.pushed >= 0.5 ? spot.from + 1 : spot.from
            readonly property int line: Math.floor(spot.now / root.columns)
            readonly property real col: spot.now % root.columns + (spot.turning ? 0 : spot.pushed) + spot.seat.over
            readonly property bool alone: spot.line > 0 && spot.col === 0 && spot.index === spots.count - 1
            readonly property real taken: spot.alone ? 1 : Math.min(1, spot.pc)
            readonly property real drawn: Math.max(0, spot.dot.shape)
                * (spot.turning ? spot.dot.smooth(Math.abs(1 - 2 * spot.pushed)) : 1)

            onWantedChanged: flow.follow(spot)
            Component.onCompleted: flow.follow(spot)

            visible: spot.pc > 0.001
            x: spot.col * root.step - (1 - spot.taken) * root.step / 2
            y: spot.line * root.step
            width: root.plate
            height: root.plate

            TrayCell {
                anchors.centerIn: parent
                anchors.alignWhenCentered: !flow.moving
                tray: spot.leaving ? null : book.itemOf(spot.key)
                iconPx: root.iconPx
                plate: root.plate
                iconGrow: 0.55 + 0.45 * Math.min(1.04, spot.drawn)
                opacity: spot.dot.fade(spot.drawn, true)
                tips: true
                glide: trayGlide
                onMenuRequested: (it, src) => root.menuRequested(it, src)
                onActivated: root.activated()
            }
        }
    }
}
