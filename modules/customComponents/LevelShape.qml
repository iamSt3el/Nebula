import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property string symbol: "speaker"
    property real u: 1
    property color color: "white"
    property color markColor: root.color
    property color farColor: root.color
    property int lit: 8
    property real angle: 0
    property real weight: 2.4

    readonly property bool sunny: root.symbol === "sun" || root.symbol === "sunBig"
    readonly property bool speaking: root.symbol.indexOf("speaker") === 0

    width: 20 * root.u
    height: 20 * root.u

    function n(v) {
        return (v * root.u).toFixed(3) + " "
    }

    function poly(points) {
        return points.map((q, i) => (i ? "L" : "M") + root.n(q[0]) + root.n(q[1])).join("") + "Z"
    }

    function ringPath(r) {
        return "M" + root.n(10 - r) + root.n(10) + "A" + root.n(r) + root.n(r) + "0 1 1 " + root.n(10 + r) + root.n(10)
            + "A" + root.n(r) + root.n(r) + "0 1 1 " + root.n(10 - r) + root.n(10) + "Z"
    }

    function arcPath(r) {
        const x = 9.2 + r * Math.cos(0.82)
        const y = r * Math.sin(0.82)
        return "M" + root.n(x) + root.n(10 - y) + "A" + root.n(r) + root.n(r) + "0 0 1 " + root.n(x) + root.n(10 + y)
    }

    function rayPath(from, to) {
        const a = root.symbol === "sunBig" ? 8.3 : 7.3
        const b = root.symbol === "sunBig" ? 8.8 : 8.7
        let d = ""
        for (let i = from; i < to; i++) {
            const t = i * Math.PI / 4 - Math.PI / 2
            d += "M" + root.n(10 + a * Math.cos(t)) + root.n(10 + a * Math.sin(t))
                + "L" + root.n(10 + b * Math.cos(t)) + root.n(10 + b * Math.sin(t))
        }
        return d
    }

    function cupPath(x) {
        const r = "A" + root.n(2) + root.n(2) + "0 0 1 "
        return "M" + root.n(x + 2) + root.n(10.5) + "H" + root.n(x + 3) + r + root.n(x + 5) + root.n(12.5)
            + "V" + root.n(16.5) + r + root.n(x + 3) + root.n(18.5) + "H" + root.n(x + 2) + r + root.n(x) + root.n(16.5)
            + "V" + root.n(12.5) + r + root.n(x + 2) + root.n(10.5) + "Z"
    }

    function flowerPath() {
        const q = []
        for (let i = 0; i < 96; i++) {
            const t = i / 96 * 2 * Math.PI
            const r = 8.85 + 0.85 * Math.cos(8 * t)
            q.push([10 + r * Math.cos(t), 10 + r * Math.sin(t)])
        }
        return root.poly(q)
    }

    readonly property string bodyPath: {
        switch (root.symbol) {
        case "speaker":
        case "speakerOff":
            return root.poly([[1.8, 7.4], [4.6, 7.4], [8.6, 3.6], [8.6, 16.4], [4.6, 12.6], [1.8, 12.6]])
        case "speakerBig":
        case "speakerBigOff":
            return root.poly([[2.2, 6.8], [6, 6.8], [13, 1.8], [13, 18.2], [6, 13.2], [2.2, 13.2]])
        case "headphones":
            return root.cupPath(1.6) + root.cupPath(13.4)
        case "sun":
            return root.ringPath(4.4)
        case "sunBig":
            return root.ringPath(5.4)
        case "disc":
            return root.ringPath(9.7)
        case "flower":
            return root.flowerPath()
        }
        return ""
    }

    readonly property string markPath: {
        switch (root.symbol) {
        case "speaker":
            return root.arcPath(4.2)
        case "speakerOff":
            return "M" + root.n(12.6) + root.n(7.4) + "L" + root.n(17.8) + root.n(12.6)
                + "M" + root.n(17.8) + root.n(7.4) + "L" + root.n(12.6) + root.n(12.6)
        case "speakerBig":
            return "M" + root.n(17.2) + root.n(6.4) + "A" + root.n(5) + root.n(5) + "0 0 1 " + root.n(17.2) + root.n(13.6)
        case "headphones":
            return "M" + root.n(3) + root.n(12) + "V" + root.n(10) + "A" + root.n(7) + root.n(7) + "0 0 1 "
                + root.n(17) + root.n(10) + "V" + root.n(12)
        case "sun":
        case "sunBig":
            return root.rayPath(0, root.lit)
        case "slash":
            return "M" + root.n(2.5) + root.n(2.5) + "L" + root.n(18) + root.n(18)
        }
        return ""
    }

    readonly property string farPath: root.symbol === "speaker" ? root.arcPath(8.2)
        : root.sunny ? root.rayPath(root.lit, 8) : ""

    Shape {
        width: root.width
        height: root.height
        rotation: root.angle
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.bodyPath !== "" ? root.color : "transparent"
            strokeColor: root.speaking ? root.color : "transparent"
            strokeWidth: root.speaking ? (root.symbol.indexOf("Big") > 0 ? 2.4 : 1.8) * root.u : -1
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.bodyPath }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.markPath !== "" ? root.markColor : "transparent"
            strokeWidth: root.weight * root.u
            capStyle: root.symbol === "headphones" ? ShapePath.FlatCap : ShapePath.RoundCap
            PathSvg { path: root.markPath }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.farPath !== "" ? root.farColor : "transparent"
            strokeWidth: root.weight * root.u
            capStyle: ShapePath.RoundCap
            PathSvg { path: root.farPath }
        }
    }
}
