import QtQuick
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(6), WidgetSizes.span(3))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false

    readonly property string family: SettingsConfig.general.displayFont ?? "Titan One"

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { rows: [{ key: "clockStacked", label: "Stacked", sub: "Hours above minutes, without the dots", def: false }] }
    }

    FontMetrics {
        id: fm
        font.family: root.family
        font.pixelSize: 100
    }

    readonly property var liveDigits: (t.hourPad + t.minute).split("")
    property var digits: root.liveDigits
    property real spread: 0
    property real loose: 0
    property bool solid: true
    readonly property rect zero: { fm.font; return fm.tightBoundingRect("0") }
    readonly property var boxes: { fm.font; return root.digits.map(c => fm.tightBoundingRect(c)) }
    readonly property real tuck: 5
    readonly property real colTuck: 12
    readonly property real rowGap: -root.tuck
    readonly property real capH: root.zero.height
    readonly property real cell: {
        fm.font
        let m = 0
        for (const d of "0123456789")
            m = Math.max(m, fm.tightBoundingRect(d).width)
        return m
    }
    readonly property bool lined: !(SettingsConfig.widgets.clockStacked ?? false)
    readonly property var order: root.lined ? [0, 1, 4, 2, 3] : [0, 1, 2, 3]
    readonly property rect dots: { fm.font; return fm.tightBoundingRect(":") }
    readonly property real dotGap: 6
    readonly property real dotShift: root.zero.y + root.zero.height / 2 - root.dots.y - root.dots.height / 2
    readonly property var lineX: {
        const b = root.boxes
        const hold = i => b[i].width - (root.digits[i] === "1" ? root.colTuck * 0.3 : root.colTuck)
        const one = hold(0)
        const colon = one + b[1].width + root.dotGap
        const two = colon + root.dots.width + root.dotGap
        const three = two + hold(2)
        return [0, one, two, three, colon, three + b[3].width]
    }
    readonly property real inkW: root.lined ? 4 * root.cell - 2 * root.colTuck + 2 * root.dotGap + root.dots.width : 2 * root.cell - root.colTuck
    readonly property real inkH: root.lined ? root.capH : 2 * root.capH + root.rowGap

    readonly property real dateH: t.showDate ? Math.round(Math.max(14, Math.min(root.height * 0.055, root.width * (root.lined ? 0.04 : 0.085)))) : 0
    readonly property real margin: Math.round(Math.min(root.width, root.height) * 0.04)
    readonly property real zoom: Math.max(0.05, Math.min((root.width - 2 * root.margin) / root.inkW,
                                                        (root.height - 2 * root.margin - (t.showDate ? root.dateH * 2.2 : 0)) / root.inkH))
    readonly property int glyphPx: Math.round(100 * root.zoom)
    readonly property real blockW: root.inkW * root.zoom
    readonly property real blockH: root.inkH * root.zoom + (t.showDate ? root.dateH * 2.2 : 0)
    readonly property real originX: (root.width - root.blockW) / 2
    readonly property real originY: (root.height - root.blockH) / 2
    readonly property real ring: Math.max(2, 0.04 * root.glyphPx)

    function glyphX(i) {
        if (root.lined)
            return root.originX + ((root.inkW - root.lineX[5]) / 2 + root.lineX[i] - (i === 4 ? root.dots : root.boxes[i]).x) * root.zoom
        if (i === 4)
            return root.originX
        const w = root.boxes[i].width
        const ink = (i % 2 === 0 ? 0 : root.cell - root.colTuck) + (root.cell - w) / 2
        return root.originX + (ink - root.boxes[i].x) * root.zoom
    }

    function baseOf(i) {
        const down = i === 4 ? root.dotShift : i < 2 || root.lined ? 0 : root.capH + root.rowGap
        return root.originY + (root.capH + down) * root.zoom
    }

    function tone(i) {
        return (root.lined ? i === 0 || i === 2 : i === 0 || i === 3) ? t.ink : t.accent
    }

    function glyph(i) {
        return {
            ch: i === 4 ? ":" : root.digits[i],
            x: root.glyphX(i),
            y: root.baseOf(i),
            color: root.tone(i)
        }
    }

    function rowRect(i) {
        const a = root.boxes[i]
        const b = root.boxes[i + 1]
        const left = root.glyphX(i) + a.x * root.zoom
        const right = root.glyphX(i + 1) + (b.x + b.width) * root.zoom
        return Qt.rect(left, root.baseOf(i) + root.zero.y * root.zoom, right - left, root.zero.height * root.zoom)
    }

    function dotRect() {
        return Qt.rect(root.glyphX(4) + root.dots.x * root.zoom, root.baseOf(4) + root.dots.y * root.zoom, root.dots.width * root.zoom, root.dots.height * root.zoom)
    }

    readonly property var handoffParts: {
        const parts = [
            { role: "hours", rect: root.rowRect(0), face: hoursFace },
            { role: "minutes", rect: root.rowRect(2), face: minutesFace }
        ]
        if (root.lined)
            parts.push({ role: "colon", rect: root.dotRect(), face: dotsFace })
        if (t.showDate)
            parts.push({ role: "date", rect: Qt.rect(dateLine.x, dateLine.y, dateLine.width, dateLine.height), face: dateFace })
        return parts
    }

    component RowCut: CutText {
        property var indices: []
        visible: root.solid
        width: Math.ceil(root.width)
        height: Math.ceil(root.height)
        family: root.family
        px: root.glyphPx
        ring: root.ring
        round: 0
        glyphs: indices.map(i => root.glyph(i))
    }

    component Loose: Item {
        id: looseLayer
        property var indices: []
        width: Math.ceil(root.width)
        height: Math.ceil(root.height)
        visible: root.loose > 0.001
        opacity: root.loose
        layer.enabled: root.loose > 0.001 && root.loose < 0.999

        Repeater {
            model: looseLayer.indices

            Text {
                required property int modelData
                x: Math.round(root.glyphX(modelData) + (modelData === 4 ? 0 : root.lined ? (modelData - 1.5) * 0.06 : modelData % 2 ? 0.07 : -0.07) * root.glyphPx * root.spread)
                y: Math.round(root.baseOf(modelData) + (modelData === 4 ? 0 : (root.lined ? modelData % 2 === 0 : modelData < 2) ? -1 : 1) * 0.04 * root.glyphPx * root.spread - baselineOffset)
                text: modelData === 4 ? ":" : root.digits[modelData] ?? ""
                color: root.tone(modelData)
                font.family: root.family
                font.pixelSize: root.glyphPx
                font.hintingPreference: Font.PreferNoHinting
                font.kerning: false
                renderType: Text.NativeRendering
            }
        }
    }

    readonly property var curveSpring: [0.34, 1.3, 0.64, 1, 1, 1]
    readonly property var curveOut: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var curveStd: [0.2, 0, 0, 1, 1, 1]

    onLiveDigitsChanged: {
        if (root.preview || GlobalStates.sessionLocked || !root.visible) {
            root.digits = root.liveDigits
            return
        }
        enterAnim.stop()
        pulse.restart()
    }

    onLinedChanged: {
        if (!root.preview && !GlobalStates.sessionLocked) {
            root.settle()
            enterAnim.restart()
        }
    }

    function settle() {
        enterAnim.stop()
        pulse.stop()
        root.spread = 0
        root.solid = true
        root.digits = root.liveDigits
    }

    Connections {
        target: GlobalStates
        enabled: !root.preview
        function onSessionLockedChanged() {
            root.settle()
            if (GlobalStates.sessionLocked) {
                cutIn.stop()
                cutOut.restart()
            } else {
                cutOut.stop()
                cutIn.restart()
            }
        }
    }

    QtObject {
        Component.onCompleted: {
            root.digits = root.liveDigits
            if (!root.preview && !GlobalStates.sessionLocked)
                enterAnim.start()
        }
    }

    SequentialAnimation {
        id: enterAnim
        PropertyAction { target: root; property: "solid"; value: false }
        PropertyAction { target: root; property: "loose"; value: 1 }
        PropertyAction { target: root; property: "spread"; value: 1 }
        PauseAnimation { duration: 120 }
        NumberAnimation { target: root; property: "spread"; to: 0; duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveSpring }
        PropertyAction { target: root; property: "solid"; value: true }
        NumberAnimation { target: root; property: "loose"; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStd }
    }

    SequentialAnimation {
        id: pulse
        NumberAnimation { target: root; property: "loose"; to: 1; duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStd }
        PropertyAction { target: root; property: "solid"; value: false }
        NumberAnimation { target: root; property: "spread"; to: 1; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveOut }
        ScriptAction { script: root.digits = root.liveDigits }
        NumberAnimation { target: root; property: "spread"; to: 0; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveSpring }
        PropertyAction { target: root; property: "solid"; value: true }
        NumberAnimation { target: root; property: "loose"; to: 0; duration: 360; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStd }
    }

    NumberAnimation {
        id: cutOut
        target: root
        property: "loose"
        to: 1
        duration: 320
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.curveStd
    }

    SequentialAnimation {
        id: cutIn
        PauseAnimation { duration: 160 }
        NumberAnimation { target: root; property: "loose"; to: 0; duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStd }
    }

    component DateLine: Text {
        x: Math.round((root.width - width) / 2)
        y: Math.round(root.originY + root.inkH * root.zoom + root.dateH * (root.lined ? 0.95 : 0.7))
        text: ((root.lined ? root.cols < 3 : root.compact) ? t.weekday.slice(0, 3) + "  " + t.day + " " + t.month.slice(0, 3) : t.weekday + "  " + t.day + " " + t.month).toUpperCase()
        color: t.ink
        font.family: "Rubik"
        font.pixelSize: root.dateH
        font.weight: 600
        font.letterSpacing: root.dateH * 0.18
        renderType: Text.NativeRendering
    }

    component Face: ClockLift {
        width: root.width
        height: root.height
    }

    Component {
        id: hoursFace
        Face {
            RowCut { indices: [0, 1] }
            Loose { indices: [0, 1] }
        }
    }

    Component {
        id: minutesFace
        Face {
            RowCut { indices: [2, 3] }
            Loose { indices: [2, 3] }
        }
    }

    Component {
        id: dotsFace
        Face {
            RowCut { indices: [4] }
            Loose { indices: [4] }
        }
    }

    Component {
        id: dateFace
        Face { DateLine {} }
    }

    MotionEnter {
        anchors.fill: parent
        dy: 30
        fromScale: 0.96
        animated: !root.preview

        ClockLift {
            anchors.fill: parent

            RowCut {
                indices: root.order
            }

            Loose {
                indices: root.order
            }

            DateLine {
                id: dateLine
                visible: t.showDate
            }
        }
    }
}
