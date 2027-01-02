import QtQuick
import qs.modules.utils

MouseArea {
    id: root

    required property var ring
    property real shown: 0
    property real reach: 12
    property real dot: 12
    property real at: -1

    readonly property bool dragging: root.at >= 0
    readonly property bool active: root.enabled && (root.containsMouse || root.dragging)
    readonly property string outline: root.ring.toShape + root.ring.progress + "/" + root.ring.width
    readonly property var spot: root.outline !== "" && root.active
        ? root.ring.pointAtProgress(root.shown) : null

    signal dropped(real fraction)

    hoverEnabled: true
    preventStealing: true
    cursorShape: Qt.PointingHandCursor

    containmentMask: QtObject {
        function contains(p: point): bool {
            return root.ring.nearRing(p.x, p.y, root.reach)
        }
    }

    function follow(x, y) {
        const to = root.ring.progressAt(x, y)
        if (root.dragging && Math.abs(to - root.at) > 0.5)
            return root.at > 0.5 ? 1 : 0
        return to
    }

    onPressed: e => root.at = root.follow(e.x, e.y)
    onPositionChanged: e => {
        if (root.pressed && root.dragging)
            root.at = root.follow(e.x, e.y)
    }
    onReleased: {
        if (root.dragging)
            root.dropped(root.at)
        root.at = -1
    }
    onCanceled: root.at = -1

    Rectangle {
        width: root.dot
        height: root.dot
        radius: root.dot / 2
        x: (root.spot?.x ?? 0) - width / 2
        y: (root.spot?.y ?? 0) - height / 2
        color: Colors.primary
        visible: !!root.spot
    }
}
