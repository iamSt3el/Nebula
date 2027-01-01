import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings

Item {
    id: view

    property bool greeter: false
    property real fullWidth: view.width
    property real corner: 20
    property bool flip: false
    property bool waiting: false
    property real p: 0

    readonly property LockPickerSlot front: view.flip ? slotB : slotA
    readonly property LockPickerSlot back: view.flip ? slotA : slotB

    function show(style, live, how) {
        view.settle()
        const b = view.back
        b.on = false
        b.kind = how?.kind ?? "fade"
        b.dir = how?.dir ?? 1
        b.fromX = how?.x ?? 0
        b.fromWidth = how?.width ?? 40
        b.style = style
        b.live = live
        b.on = true
        view.waiting = true
        view.check()
    }

    function rest() {
        const s = view.waiting ? view.back : view.front
        if (s.on && s.live)
            view.show(s.style, false)
    }

    function check() {
        if (!view.waiting || !view.back.loaded)
            return
        warm.restart()
    }

    function settle() {
        view.waiting = false
        warm.stop()
        if (!anim.running)
            return
        anim.stop()
        view.finish()
    }

    function finish() {
        const old = view.front
        view.flip = !view.flip
        old.on = false
        view.p = 0
    }

    Timer {
        id: warm
        interval: 40
        onTriggered: {
            view.waiting = false
            anim.duration = M3Motion.scaled(view.back.kind === "rise" ? 540 : view.back.kind === "pour" ? 480 : 160)
            anim.restart()
        }
    }

    NumberAnimation {
        id: anim
        target: view
        property: "p"
        from: 0
        to: 1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
        onFinished: view.finish()
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: view.corner
        color: Colors.surfaceContainerHighest
        visible: !view.front.on

        Image {
            anchors.fill: parent
            source: WallpaperTheme.wallpaperScreen
            sourceSize.width: 1920
            sourceSize.height: 1080
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    LockPickerSlot {
        id: slotA
        readonly property bool isFront: !view.flip
        z: slotA.isFront ? 0 : 1
        radius: view.corner
        greeter: view.greeter
        boxWidth: view.width
        boxHeight: view.height
        fullWidth: view.fullWidth
        t: slotA.isFront ? 1 : view.p
        away: slotA.isFront && slotB.kind !== "fade" ? view.p : 0
        awayDir: slotB.kind === "pour" ? slotB.dir : 0
        onLoadedChanged: view.check()
    }

    LockPickerSlot {
        id: slotB
        readonly property bool isFront: view.flip
        z: slotB.isFront ? 0 : 1
        radius: view.corner
        greeter: view.greeter
        boxWidth: view.width
        boxHeight: view.height
        fullWidth: view.fullWidth
        t: slotB.isFront ? 1 : view.p
        away: slotB.isFront && slotA.kind !== "fade" ? view.p : 0
        awayDir: slotA.kind === "pour" ? slotA.dir : 0
        onLoadedChanged: view.check()
    }
}
