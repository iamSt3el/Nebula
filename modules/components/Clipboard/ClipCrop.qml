import QtQuick
import qs.modules.utils

Item {
    id: crop

    required property ClipPicture picture

    readonly property rect p: crop.picture.painted
    readonly property bool usable: sel.width >= 4 && sel.height >= 4
    readonly property rect area: {
        const k = crop.picture.dims.width / Math.max(1, crop.p.width)
        return Qt.rect(Math.round((sel.x - crop.p.x) * k), Math.round((sel.y - crop.p.y) * k),
                       Math.round(sel.width * k), Math.round(sel.height * k))
    }

    component Shade: Rectangle { color: Qt.alpha(Colors.scrim, 0.55) }

    Shade { x: crop.p.x; y: crop.p.y; width: crop.p.width; height: sel.y - crop.p.y }
    Shade { x: crop.p.x; y: sel.y + sel.height; width: crop.p.width; height: crop.p.y + crop.p.height - sel.y - sel.height }
    Shade { x: crop.p.x; y: sel.y; width: sel.x - crop.p.x; height: sel.height }
    Shade { x: sel.x + sel.width; y: sel.y; width: crop.p.x + crop.p.width - sel.x - sel.width; height: sel.height }

    Rectangle {
        id: sel
        x: crop.p.x
        y: crop.p.y
        color: "transparent"
        border.width: crop.usable ? 2 : 0
        border.color: Colors.primary
    }

    MouseArea {
        id: area
        x: crop.p.x
        y: crop.p.y
        width: crop.p.width
        height: crop.p.height
        cursorShape: Qt.CrossCursor
        preventStealing: true
        property point start

        function at(mx, my) {
            return Qt.point(crop.p.x + Math.max(0, Math.min(area.width, mx)), crop.p.y + Math.max(0, Math.min(area.height, my)))
        }

        onPressed: mouse => {
            area.start = area.at(mouse.x, mouse.y)
            sel.x = area.start.x
            sel.y = area.start.y
            sel.width = 0
            sel.height = 0
        }
        onPositionChanged: mouse => {
            const q = area.at(mouse.x, mouse.y)
            sel.x = Math.min(area.start.x, q.x)
            sel.y = Math.min(area.start.y, q.y)
            sel.width = Math.abs(q.x - area.start.x)
            sel.height = Math.abs(q.y - area.start.y)
        }
    }
}
