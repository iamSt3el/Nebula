pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: morph

    property Item origin: null
    property Component page: null
    property rect pageBox: Qt.rect(0, 0, morph.width, morph.height)
    property bool far: false
    readonly property color tileColor: morph.seated ? morph.origin.color : Colors.surfaceContainerHigh
    readonly property color restColor: Colors.surfaceContainerHigh

    property bool opened: false
    property real p: 0
    property real ink: 0
    property real homeInk: 1

    readonly property bool live: morph.opened || morph.p > 0
    readonly property bool busy: openAnim.running || closeAnim.running
    readonly property Item pageItem: loader.item as Item
    readonly property bool seated: morph.origin !== null && morph.origin.width > 8 && morph.origin.height > 8

    readonly property rect from: {
        const reads = [morph.p, morph.width, morph.height]
        const b = morph.pageBox
        if (!morph.seated || reads.length === 0)
            return Qt.rect(b.x + b.width / 2 - 100, b.y, 200, 56)
        const o = morph.origin.mapToItem(morph, 0, 0)
        return Qt.rect(o.x, o.y, morph.origin.width, morph.origin.height)
    }

    function mix(a, b) {
        return a + (b - a) * morph.p
    }

    function tone(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t)
    }

    function open() {
        closeAnim.stop()
        morph.opened = true
        openAnim.restart()
    }

    function close() {
        if (!morph.opened)
            return
        openAnim.stop()
        morph.opened = false
        closeAnim.restart()
    }

    function reset() {
        openAnim.stop()
        closeAnim.stop()
        morph.opened = false
        morph.p = 0
        morph.ink = 0
    }

    ParallelAnimation {
        id: openAnim
        NumberAnimation {
            target: morph; property: "p"; to: 1
            duration: M3Motion.morph.openDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.morph.curve
        }
        NumberAnimation {
            target: morph; property: "homeInk"; to: 0
            duration: M3Motion.scaled(90)
        }
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.scaled(170) }
            NumberAnimation {
                target: morph; property: "ink"; to: 1
                duration: M3Motion.scaled(200)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.3, 0, 0.1, 1, 1, 1]
            }
        }
    }

    ParallelAnimation {
        id: closeAnim
        NumberAnimation {
            target: morph; property: "p"; to: 0
            duration: M3Motion.container.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.3, 0, 0.1, 1, 1, 1]
        }
        NumberAnimation {
            target: morph; property: "ink"; to: 0
            duration: M3Motion.scaled(70)
        }
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.scaled(120) }
            NumberAnimation {
                target: morph; property: "homeInk"; to: 1
                duration: M3Motion.scaled(200)
                easing.type: Easing.OutCubic
            }
        }
    }

    Item {
        id: card
        x: Math.round(morph.mix(morph.from.x, morph.pageBox.x))
        y: Math.round(morph.mix(morph.from.y, morph.pageBox.y))
        width: Math.round(morph.mix(morph.from.width, morph.pageBox.width))
        height: Math.round(morph.mix(morph.from.height, morph.pageBox.height))
        visible: morph.live
        clip: morph.busy

        Rectangle {
            readonly property real k: Math.max(0, Math.min(1, (morph.p - 0.45) / 0.45))
            anchors.fill: parent
            visible: morph.busy && opacity > 0.01
            radius: Math.min(28, height / 2)
            color: morph.tone(morph.tileColor, morph.restColor, Math.max(0, Math.min(1, (morph.p - 0.15) / 0.45)))
            opacity: 1 - k * k * (3 - 2 * k)
        }

        ShaderEffectSource {
            visible: morph.busy && morph.seated && opacity > 0.01
            width: morph.from.width
            height: morph.from.height
            sourceItem: morph.busy ? morph.origin : null
            opacity: 1 - Math.min(1, morph.p / 0.15)
        }

        Item {
            id: holder
            x: Math.round((card.width - width) / 2)
            y: Math.round((morph.far ? 1 : -1) * (morph.opened ? 8 : 6) * (1 - morph.ink))
            width: morph.pageBox.width
            height: morph.pageBox.height
            opacity: morph.ink
            enabled: morph.opened

            Loader {
                id: loader
                anchors.fill: parent
                active: morph.live && morph.page !== null
                sourceComponent: morph.page
            }
        }
    }

    Item {
        id: flight

        readonly property Item chip: morph.origin ? morph.origin.morphChip : null
        readonly property Item icon: morph.origin ? morph.origin.morphIcon : null
        readonly property Item label: morph.origin ? morph.origin.morphTitle : null
        readonly property Item back: morph.pageItem ? morph.pageItem.morphBack : null
        readonly property Item heading: morph.pageItem ? morph.pageItem.morphTitle : null
        readonly property bool on: morph.busy && morph.seated && !!flight.chip && !!flight.icon && !!flight.label
            && !!flight.back && !!flight.heading
        readonly property real k: Math.max(0, Math.min(1, (morph.p - M3Motion.hero.fadeFrom) / M3Motion.hero.fadeSpan))

        readonly property point chipAt: flight.spot(flight.chip, flight.back, 0, 0, morph.p)
        readonly property point textAt: flight.on
            ? flight.spot(flight.label, flight.heading, flight.label.baselineOffset, flight.heading.baselineOffset, morph.p)
            : Qt.point(0, 0)

        function spot(src, dst, srcDy, dstDy, t) {
            if (!flight.on)
                return Qt.point(0, 0)
            const a = src.mapToItem(morph, 0, srcDy)
            const b = dst.mapToItem(holder, 0, dstDy)
            return Qt.point(a.x + (b.x + morph.pageBox.x - a.x) * t, a.y + (b.y + morph.pageBox.y - a.y) * t)
        }

        anchors.fill: parent
        visible: flight.on

        Binding {
            target: flight.chip
            property: "opacity"
            value: 0
            when: flight.on
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: flight.label
            property: "opacity"
            value: 0
            when: flight.on
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: flight.back
            property: "opacity"
            value: 0
            when: flight.on
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: flight.heading
            property: "opacity"
            value: 0
            when: flight.on
            restoreMode: Binding.RestoreBindingOrValue
        }

        Rectangle {
            x: flight.chipAt.x
            y: flight.chipAt.y
            width: flight.on ? morph.mix(flight.chip.width, flight.back.width) : 0
            height: width
            radius: width / 2
            color: flight.on ? morph.tone(flight.chip.color, flight.back.color, morph.p) : "transparent"

            Text {
                anchors.centerIn: parent
                text: flight.on ? flight.icon.text : ""
                renderType: Text.NativeRendering
                font.family: flight.on && flight.icon.fill >= 0.5 ? IconFont.filledFamily : IconFont.family
                font.pixelSize: flight.on ? flight.icon.font.pixelSize : 20
                color: flight.on ? flight.icon.color : "transparent"
                opacity: 1 - flight.k
            }

            Text {
                anchors.centerIn: parent
                text: flight.on ? flight.back.icon : ""
                renderType: Text.NativeRendering
                font.family: IconFont.family
                font.pixelSize: flight.on ? flight.back.iconSize : 20
                color: flight.on ? flight.back.iconColor : "transparent"
                opacity: flight.k
            }
        }

        Repeater {
            model: 2

            Text {
                id: word
                required property int index
                readonly property Item face: !flight.on ? null : word.index === 0 ? flight.label : flight.heading
                x: flight.textAt.x
                y: flight.textAt.y - baselineOffset
                text: word.face ? word.face.text : ""
                renderType: Text.QtRendering
                font.family: word.face ? word.face.font.family : ""
                font.weight: word.face ? word.face.font.weight : Font.Normal
                font.pixelSize: flight.on ? Math.round(morph.mix(flight.label.font.pixelSize, flight.heading.font.pixelSize)) : 12
                color: word.face ? word.face.color : "transparent"
                opacity: word.index === 0 ? 1 - flight.k : flight.k
            }
        }
    }
}
