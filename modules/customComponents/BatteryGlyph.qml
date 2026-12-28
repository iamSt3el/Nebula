import QtQuick
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.settings

Item {
    id: root

    property string kind: "solid"
    property real level: 0
    property bool charging: false
    property bool plugged: false
    property bool saver: false
    property bool missing: false
    property real size: 20
    property bool mono: false
    property color ink: Colors.surfaceText
    property color ground: Colors.surface
    property real zapAngle: 0
    property bool armed: false

    readonly property real u: root.size / 20
    readonly property int pct: Math.max(0, Math.min(100, Math.round(root.level * 100)))
    readonly property real shown: root.missing ? 0 : root.pct / 100
    readonly property bool onPower: !root.missing && (root.charging || root.plugged)
    readonly property bool low: !root.missing && !root.onPower && root.pct < 20

    readonly property bool isSolid: root.kind === "solid"
    readonly property bool isNumber: root.kind === "number"
    readonly property bool isOutline: root.kind === "outline"
    readonly property bool isBars: root.kind === "bars"
    readonly property bool isUpright: root.kind === "upright"
    readonly property bool isRing: root.kind === "ring"
    readonly property bool isFilled: root.isSolid || root.isNumber || root.isUpright

    readonly property color tone: root.mono ? root.ink
        : root.low ? Colors.error
        : root.onPower ? Colors.primary
        : root.saver ? Colors.tertiary
        : root.ink
    readonly property color track: Qt.tint(root.ground, Qt.alpha(root.ink, root.isNumber ? 0.56 : root.isFilled ? 0.44 : 0.26))
    readonly property color line: root.missing ? Colors.outline : root.low && !root.mono ? Colors.error : root.ink

    readonly property var boltAt: root.isSolid ? [7, 4.2, 11.6]
        : root.isUpright ? [3, 5.7, 11.6]
        : root.isOutline ? [22, 3.5, 13]
        : root.isBars ? [18, 3.5, 13]
        : [7.1, 5.3, 9.4]
    readonly property bool boltShown: root.onPower && !root.isNumber
    readonly property bool boltCut: root.isSolid || root.isUpright

    function p(v) {
        return v * root.u
    }

    readonly property real units: root.isNumber ? 28
        : root.isOutline ? (root.boltShown ? 30 : 24)
        : root.isBars ? (root.boltShown ? 26 : 16)
        : root.isUpright ? 13
        : root.isRing ? 20 : 24

    implicitWidth: Math.round(root.p(root.units))
    implicitHeight: root.size

    Timer {
        interval: 1500
        running: true
        onTriggered: root.armed = true
    }

    onOnPowerChanged: if (root.onPower && root.armed) zap.restart()

    SequentialAnimation {
        id: zap
        NumberAnimation { target: root; property: "zapAngle"; to: -25; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "zapAngle"; to: 10; duration: 180; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "zapAngle"; to: 0; duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.34, 1.36, 0.64, 1, 1, 1] }
    }

    Rectangle {
        id: body
        visible: root.isFilled
        x: 0
        y: root.p(root.isUpright ? 3 : root.isNumber ? 2 : 3)
        width: root.p(root.isUpright ? 13 : root.isNumber ? 25 : 21)
        height: root.p(root.isUpright ? 17 : root.isNumber ? 16 : 14)
        radius: root.p(root.isUpright ? 4 : root.isNumber ? 5 : 4.5)
        color: root.track
    }

    Item {
        readonly property real along: root.isUpright ? body.height : body.width
        property real cut: root.shown > 0 ? Math.max(root.p(3), along * root.shown) : 0
        visible: root.isFilled && root.shown > 0
        x: body.x
        y: root.isUpright ? body.y + body.height - height : body.y
        width: root.isUpright ? body.width : cut
        height: root.isUpright ? cut : body.height
        clip: true
        Behavior on cut { SpatialAnim { speed: "fast" } }

        Rectangle {
            y: root.isUpright ? parent.height - height : 0
            width: body.width
            height: body.height
            radius: body.radius
            color: root.tone
        }
    }

    Rectangle {
        visible: root.isUpright
        x: root.p(3.5)
        y: 0
        width: root.p(6)
        height: root.p(2)
        radius: height / 2
        color: root.shown >= 1 ? root.tone : root.track
    }

    Rectangle {
        visible: root.isSolid || root.isNumber || (root.isOutline && !root.boltShown)
        x: root.p(root.isNumber ? 26 : 22)
        y: root.p(7)
        width: root.p(2)
        height: root.p(6)
        radius: width / 2
        color: root.isOutline ? root.line : root.shown >= 1 ? root.tone : root.track
    }

    Rectangle {
        visible: root.isOutline
        x: 0
        y: root.p(3)
        width: root.p(21)
        height: root.p(14)
        radius: root.p(5)
        color: "transparent"
        border.width: Math.max(1, root.p(2))
        border.color: root.line
    }

    Rectangle {
        visible: root.isOutline && root.shown > 0
        x: root.p(3.5)
        y: root.p(6.5)
        width: root.p(Math.max(2, 14 * root.shown))
        height: root.p(7)
        radius: Math.min(width / 2, root.p(1.8))
        color: root.tone
        Behavior on width { SpatialAnim { speed: "fast" } }
    }

    Repeater {
        model: root.isBars ? 3 : 0

        Rectangle {
            required property int index
            x: root.p(index * 6)
            y: root.p(2)
            width: root.p(4)
            height: root.p(16)
            radius: width / 2
            color: index < Math.ceil(root.shown * 3) ? root.tone : root.track
            Behavior on color { EffectsColorAnim { speed: "fast" } }
        }
    }

    Shape {
        anchors.fill: parent
        visible: root.isRing
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.track
            strokeWidth: root.p(4)
            PathAngleArc {
                centerX: root.p(10)
                centerY: root.p(10)
                radiusX: root.p(8)
                radiusY: root.p(8)
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.shown > 0 ? root.tone : "transparent"
            strokeWidth: root.p(4)
            capStyle: ShapePath.FlatCap
            PathAngleArc {
                centerX: root.p(10)
                centerY: root.p(10)
                radiusX: root.p(8)
                radiusY: root.p(8)
                startAngle: -90
                sweepAngle: 360 * Math.min(0.999, Math.max(0.03, root.shown))
            }
        }
    }

    Shape {
        id: bolt
        readonly property real k: root.p(root.boltAt[2]) / 16
        visible: root.boltShown
        x: root.p(root.boltAt[0])
        y: root.p(root.boltAt[1])
        width: 10 * bolt.k
        height: 16 * bolt.k
        rotation: root.zapAngle
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.boltCut ? root.ground : root.tone
            strokeColor: "transparent"
            PathPolyline {
                path: [[6.6, 0], [0, 9.2], [4.1, 9.2], [3, 16], [10, 6.4], [5.7, 6.4], [6.6, 0]].map(q => Qt.point(q[0] * bolt.k, q[1] * bolt.k))
            }
        }
    }

    MaterialIconSymbol {
        visible: root.isSolid && root.saver && !root.onPower && !root.missing
        x: Math.round(body.x + (body.width - width) / 2)
        y: Math.round(body.y + (body.height - height) / 2)
        content: "eco"
        fill: 1
        iconSize: root.p(12)
        customColor: root.ground
    }

    Text {
        visible: root.isNumber
        x: body.x
        y: body.y
        width: body.width
        height: body.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.missing ? "–" : root.pct
        color: root.ground
        font.family: SettingsConfig.general.defaultFont ?? "Rubik"
        font.pixelSize: Math.max(6, Math.round(root.p(root.pct >= 100 ? 10 : 12.5)))
        font.weight: 700
        font.features: { "tnum": 1 }
        renderType: Text.NativeRendering
    }

    Rectangle {
        visible: root.missing && !root.isNumber && !root.isBars
        x: (root.p(root.isUpright ? 13 : root.isRing ? 20 : 21) - width) / 2
        y: root.p(root.isUpright ? 11.5 : 10) - height / 2
        width: root.p(6)
        height: root.p(2)
        radius: height / 2
        color: root.boltCut ? root.ground : Colors.outline
    }
}
