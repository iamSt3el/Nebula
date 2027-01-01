pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property string hour: ""
    property string minute: ""
    property bool on: false
    property bool animated: true
    property bool quick: false
    property color ink: "white"
    property real from: 90
    property real to: root.width - 90
    property real gapAt: root.width / 2
    property real base: root.height / 2
    property real cap: 500
    property real drop: root.height
    property int lead: 0
    property int spread: 390
    property int rise: 660

    readonly property string phrase: root.hour + " " + root.minute
    readonly property real _extra: 0.5 * fm.advanceWidth(" ")
    readonly property real _loose: 0.012 * probe.font.pixelSize
    readonly property var _stops: {
        const out = []
        for (let i = 0; i < root.phrase.length; i++)
            out.push(fm.advanceWidth(root.phrase.slice(0, i + 1)) - fm.advanceWidth(root.phrase.charAt(i)) + i * root._loose + (i > root.hour.length ? root._extra : 0))
        out.push(fm.advanceWidth(root.phrase) + (root.phrase.length - 1) * root._loose + root._extra)
        return out
    }
    readonly property real _wide: root._stops[root._stops.length - 1]
    readonly property int px: Math.max(8, Math.floor(Math.min(root.cap, (root.to - root.from) / Math.max(1, root._wide) * fm.font.pixelSize)))
    readonly property real _k: root.px / fm.font.pixelSize
    readonly property real _start: {
        const open = root._stops[root.hour.length] * root._k
        const gap = (root._stops[root.hour.length + 1] ?? root._wide) * root._k - open
        return Math.max(root.from, Math.min(root.to - root._wide * root._k, root.gapAt - open - gap / 2))
    }
    readonly property bool busy: root._moving > 0
    property int _moving: 0

    Text {
        id: probe
        visible: false
        font.family: "Google Sans Flex"
        font.variableAxes: ({ "wght": 800, "ROND": 100, "opsz": 144, "wdth": 25 })
        font.pixelSize: 200
        font.hintingPreference: Font.PreferNoHinting
    }

    FontMetrics {
        id: fm
        font: probe.font
    }

    Repeater {
        model: root.phrase.length

        delegate: Text {
            id: letter
            required property int index
            readonly property real place: letter.index / Math.max(1, root.phrase.length - 1)
            property real up: root.animated ? 0 : 1

            x: root._start + (root._stops[letter.index] ?? 0) * root._k
            y: Math.round(root.base - letter.baselineOffset + (1 - letter.up) * root.drop)
            opacity: letter.up > 0.001 ? 1 : 0
            text: root.phrase.charAt(letter.index)
            color: root.ink
            font.family: probe.font.family
            font.variableAxes: probe.font.variableAxes
            font.pixelSize: root.px
            font.hintingPreference: Font.PreferNoHinting
            renderType: root.animated ? Text.NativeRendering : Text.CurveRendering

            function go() {
                move.stop()
                if (!root.animated) {
                    letter.up = root.on ? 1 : 0
                    return
                }
                wait.duration = root.on ? root.lead + letter.place * root.spread : letter.place * (root.quick ? 80 : 130)
                slide.to = root.on ? 1 : 0
                slide.duration = root.on ? root.rise : root.quick ? 300 : 430
                slide.easing.bezierCurve = root.on ? [0.34, 1.12, 0.3, 1.0, 1, 1] : root.quick ? [0.3, 0.0, 0.8, 0.15, 1, 1] : [0.45, 0.0, 0.2, 1.0, 1, 1]
                move.start()
            }

            Component.onCompleted: if (root.on) letter.go()

            Connections {
                target: root
                function onOnChanged() { letter.go() }
            }

            SequentialAnimation {
                id: move
                PauseAnimation { id: wait }
                NumberAnimation {
                    id: slide
                    target: letter
                    property: "up"
                    easing.type: Easing.BezierSpline
                }
            }
        }
    }
}
