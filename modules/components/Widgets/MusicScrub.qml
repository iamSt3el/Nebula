import QtQuick

MouseArea {
    id: root

    required property var track
    property real inset: 0

    enabled: root.track.canSeek
    hoverEnabled: true
    preventStealing: true
    cursorShape: Qt.PointingHandCursor

    function frac(x) {
        return (x - root.inset) / Math.max(1, root.width - root.inset * 2)
    }

    onPressed: e => root.track.drag(root.frac(e.x))
    onPositionChanged: e => {
        if (root.pressed)
            root.track.drag(root.frac(e.x))
    }
    onReleased: root.track.drop()
    onCanceled: root.track.dragTo = -1
}
