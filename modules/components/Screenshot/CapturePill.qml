import QtQuick
import qs.modules.utils

Rectangle {
    id: root

    property rect area: Qt.rect(0, 0, 0, 0)
    property var bounds: [0, 0, 0, 0]
    property bool insideAllowed: false
    default property alias content: row.data

    readonly property var spot: {
        const W = parent.width, H = parent.height, a = root.area, w = root.width, h = root.height, g = 20
        const L = root.bounds[0] + 8, T = root.bounds[1] + 8, R = W - root.bounds[2] - 8, B = H - root.bounds[3] - 8
        const mx = Math.max(L, Math.min(R - w, a.x + a.width / 2 - w / 2))
        const my = Math.max(T, Math.min(B - h, a.y + a.height / 2 - h / 2))
        if (a.y + a.height + g + h <= B) return { x: mx, y: a.y + a.height + g }
        if (a.y - g - h >= T) return { x: mx, y: a.y - g - h }
        if (a.x + a.width + g + w <= R) return { x: a.x + a.width + g, y: my }
        if (a.x - g - w >= L) return { x: a.x - g - w, y: my }
        return root.insideAllowed ? { x: mx, y: Math.min(B - h, a.y + a.height - h - g) } : null
    }

    visible: root.spot !== null
    x: Math.round(root.spot?.x ?? 0)
    y: Math.round(root.spot?.y ?? 0)
    width: row.implicitWidth + 24
    height: 52
    radius: 26
    color: Colors.surfaceContainer
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        height: 40
        spacing: 8
    }
}
