import QtQuick

Item {
    id: cell

    required property BarLane lane
    property bool wanted: true
    property real fullW: 0
    property real arriveT: 1
    property int order: 0
    property bool innerMoving: false

    readonly property BarDot dot: BarDot {}
    readonly property real pc: Math.max(0, cell.dot.room)
    readonly property real span: cell.fullW * cell.pc
    readonly property real growU: Math.max(0, cell.dot.shape) * cell.arriveT
    readonly property real fade: cell.dot.fade(cell.growU, cell.fullW <= 41)
    readonly property real iconGrow: 0.55 + 0.45 * Math.min(1.04, cell.growU)

    onWantedChanged: cell.lane.follow(cell)
    Component.onCompleted: cell.lane.follow(cell)

    visible: cell.pc > 0.001
    x: cell.lane.lay.xs[cell.order] ?? 0
    width: cell.span
}
