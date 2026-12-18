import QtQuick

Item {
    id: rise

    property real toX: 0
    property real toY: 0
    property int duration: 700
    property bool running: false

    XAnimator {
        target: rise
        from: 0
        to: rise.toX
        duration: rise.duration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
        running: rise.running
    }

    YAnimator {
        target: rise
        from: 0
        to: rise.toY
        duration: rise.duration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
        running: rise.running
    }
}
