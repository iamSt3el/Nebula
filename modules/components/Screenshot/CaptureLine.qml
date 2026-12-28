import QtQuick
import QtQuick.Shapes
import qs.modules.utils

Item {
    id: root

    property rect area: Qt.rect(0, 0, 0, 0)
    property real progress: 0
    property bool draining: false
    property real level: 0
    property var marks: []
    property color lineColor: Colors.primary
    property color headColor: Colors.error

    readonly property real line: 4
    readonly property real gap: 8
    readonly property real x0: root.area.x - root.gap
    readonly property real y0: root.area.y - root.gap
    readonly property real w: root.area.width + 2 * root.gap
    readonly property real h: root.area.height + 2 * root.gap
    readonly property real r: Math.min(18, root.w / 2, root.h / 2)
    readonly property real along: root.w - 2 * root.r
    readonly property real down: root.h - 2 * root.r
    readonly property real bend: Math.PI * root.r / 2
    readonly property real total: 2 * root.along + 2 * root.down + 4 * root.bend
    readonly property point head: root.at(root.progress)

    function at(f) {
        let d = Math.max(0, Math.min(1, f)) * root.total
        const cx = root.x0 + root.w / 2, right = root.x0 + root.w, bottom = root.y0 + root.h, r = root.r
        const turn = (ox, oy, start) => {
            const a = start + d / r
            return Qt.point(ox + r * Math.cos(a), oy + r * Math.sin(a))
        }
        if (d <= root.along / 2) return Qt.point(cx + d, root.y0)
        d -= root.along / 2
        if (d <= root.bend) return turn(right - r, root.y0 + r, -Math.PI / 2)
        d -= root.bend
        if (d <= root.down) return Qt.point(right, root.y0 + r + d)
        d -= root.down
        if (d <= root.bend) return turn(right - r, bottom - r, 0)
        d -= root.bend
        if (d <= root.along) return Qt.point(right - r - d, bottom)
        d -= root.along
        if (d <= root.bend) return turn(root.x0 + r, bottom - r, Math.PI / 2)
        d -= root.bend
        if (d <= root.down) return Qt.point(root.x0, bottom - r - d)
        d -= root.down
        if (d <= root.bend) return turn(root.x0 + r, root.y0 + r, Math.PI)
        d -= root.bend
        return Qt.point(root.x0 + r + d, root.y0)
    }

    readonly property string path: {
        const r = root.r, L = root.x0, T = root.y0, R = L + root.w, B = T + root.h, c = L + root.w / 2
        const a = (x, y) => "A" + r + " " + r + " 0 0 1 " + x + " " + y
        return "M" + c + " " + T + "H" + (R - r) + a(R, T + r) + "V" + (B - r) + a(R - r, B)
             + "H" + (L + r) + a(L, B - r) + "V" + (T + r) + a(L + r, T) + "H" + c
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.GeometryRenderer
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeColor: Qt.alpha(Colors.shadow, 0.5)
            strokeWidth: root.line
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: root.path }
        }

        ShapePath {
            strokeColor: root.lineColor
            strokeWidth: root.line
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            strokeStyle: ShapePath.DashLine
            dashPattern: {
                const full = root.total / root.line, done = Math.max(0.001, Math.min(1, root.progress) * full)
                return root.draining ? [0.001, done, Math.max(0.001, full - done), full * 2] : [done, full * 2]
            }
            PathSvg { path: root.path }
        }
    }

    Repeater {
        model: root.marks.length

        Rectangle {
            required property int index
            readonly property point spot: root.at(root.marks[index] ?? 0)
            width: 12
            height: 12
            radius: 6
            x: spot.x - 6
            y: spot.y - 6
            color: Colors.tertiary
            border.width: 2
            border.color: Colors.surface
        }
    }

    Rectangle {
        width: 10 + 5 * root.level
        height: width
        radius: width / 2
        x: root.head.x - width / 2
        y: root.head.y - height / 2
        color: root.headColor
    }
}
