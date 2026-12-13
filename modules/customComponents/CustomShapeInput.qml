import QtQuick
import Nebula
import qs.modules.utils
import qs.modules.settings
import "../MatrialShapes/material-shapes.js" as MaterialShapeFn

FocusScope {
    id: root

    property alias text: textInput.text
    property string placeholderText: ""
    property color placeholderColor: Colors.outline
    property color accentColor: Colors.primary
    property string placeholderFamily: ""
    property int placeholderSize: 20

    signal accepted()

    implicitHeight: 40

    readonly property var shapes: [
        MaterialShapeFn.getCookie9Sided(),
        MaterialShapeFn.getArch(),
        MaterialShapeFn.getClover4Leaf(),
        MaterialShapeFn.getGem(),
        MaterialShapeFn.getSunny(),
        MaterialShapeFn.getPentagon()
    ]

    readonly property real dot: Math.max(16, Math.min(22, Math.round(root.height * 0.31)))
    readonly property real box: Math.round(root.dot * 1.75)

    property int alive: 0
    property real now: 0
    property real hotUntil: 0
    property bool ticking: false

    readonly property real rowW: dotsModel.count * root.box
    readonly property real x0: root.rowW <= dotsBox.width ? (dotsBox.width - root.rowW) / 2 : dotsBox.width - root.rowW

    function c01(x) {
        return x < 0 ? 0 : x > 1 ? 1 : x
    }

    function tm(ms) {
        return ms / Math.max(0.05, M3Motion.speed)
    }

    function bez(x1, y1, x2, y2, x) {
        let t = x
        for (let i = 0; i < 8; i++) {
            const u = 1 - t
            const fx = 3 * x1 * t * u * u + 3 * x2 * t * t * u + t * t * t - x
            const dx = 3 * x1 * u * u + 6 * (x2 - x1) * t * u + 3 * (1 - x2) * t * t
            if (Math.abs(dx) < 1e-6) break
            t = root.c01(t - fx / dx)
        }
        const u = 1 - t
        return 3 * y1 * t * u * u + 3 * y2 * t * t * u + t * t * t
    }

    function wake(ms) {
        root.now = Date.now()
        root.hotUntil = Math.max(root.hotUntil, root.now + ms)
        root.ticking = true
    }

    function tick() {
        root.now = Date.now()
        let pending = false
        for (let i = dotsModel.count - 1; i >= 0; i--) {
            const d = dotsModel.get(i)
            if (d.dead < 0) continue
            if (root.tm(root.now - d.dead) > 160) dotsModel.remove(i)
            else pending = true
        }
        if (root.now > root.hotUntil && !pending)
            root.ticking = false
    }

    function dotState(born, dead) {
        if (dead > 0 && root.now > dead) {
            const k = (1 - Math.cos(Math.PI * root.c01(root.tm(root.now - dead) / 160))) / 2
            return { size: root.dot * (1 - k), morph: 1 }
        }
        const t = root.tm(root.now - born)
        if (t < 67)
            return { size: root.box * root.c01(t / 67), morph: 0 }
        if (t < 350) {
            const k = root.bez(0.7, 0, 0.6, 1, (t - 67) / 283)
            return { size: root.box - (root.box - root.dot) * k, morph: k }
        }
        return { size: root.dot, morph: 1 }
    }

    function lastAlive() {
        for (let i = dotsModel.count - 1; i >= 0; i--)
            if (dotsModel.get(i).dead < 0) return i
        return -1
    }

    ListModel { id: dotsModel }

    TextInput {
        id: textInput
        anchors.fill: parent
        color: "transparent"
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData
        font.pixelSize: 20
        enabled: root.enabled
        focus: true
        cursorDelegate: Item {}

        property int trackedLength: 0

        onLengthChanged: {
            const n = Date.now()
            const gone = trackedLength - length
            if (gone < 0) {
                for (let i = 0; i < -gone; i++) {
                    dotsModel.append({ shape: root.shapes[root.alive % root.shapes.length], born: n, dead: -1 })
                    root.alive++
                }
            } else if (gone > 0) {
                const step = gone > 1 ? Math.min(200 / gone, 40) : 0
                for (let i = 0; i < gone; i++) {
                    const k = root.lastAlive()
                    if (k < 0) break
                    dotsModel.setProperty(k, "dead", n + 1 + step * i)
                    root.alive--
                }
            }
            trackedLength = length
            root.wake(600)
        }

        onAccepted: root.accepted()
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.placeholderText
        color: root.placeholderColor
        font.pixelSize: root.placeholderSize
        font.family: root.placeholderFamily !== "" ? root.placeholderFamily : font.family
        opacity: dotsModel.count === 0 ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { EffectsAnim { speed: "fast" } }
    }

    FrameAnimation {
        running: root.ticking && root.visible
        onTriggered: root.tick()
    }

    Item {
        id: dotsBox
        anchors.fill: parent
        clip: true

        Repeater {
            model: dotsModel

            delegate: Item {
                id: cell
                required property int index
                required property string shape
                required property real born
                required property real dead

                readonly property var st: root.dotState(cell.born, cell.dead)

                width: root.box
                height: root.box
                y: Math.round((dotsBox.height - root.box) / 2)
                x: Math.round(root.x0 + cell.index * root.box)
                Behavior on x {
                    NumberAnimation {
                        duration: M3Motion.scaled(160)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0, 0, 0.2, 1, 1, 1]
                    }
                }

                ShapePainter {
                    x: Math.round((root.box - width) / 2)
                    y: x
                    width: Math.max(0, Math.round(cell.st.size))
                    height: width
                    visible: width >= 2
                    fromShape: cell.shape
                    toShape: "circle"
                    progress: root.c01(cell.st.morph)
                    color: root.accentColor
                }
            }
        }
    }
}
