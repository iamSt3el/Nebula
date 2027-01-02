import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: page

    property string stageId: "front"
    property string title: ""
    property string aside: ""
    property real maxWidth: page.view ? page.view.cardWidth : 680
    readonly property Item stageGlide: pageGlide
    readonly property Flickable flickable: flick
    default property alias content: column.data

    readonly property bool lazy: !!(page.parent && page.parent.isStageLazy)
    readonly property Item view: page.parent && page.parent.isStageView ? page.parent
        : page.lazy && page.parent.view ? page.parent.view : null
    readonly property int depth: page.view ? page.view.depthOf(page.stageId) : 0
    readonly property bool active: page.depth === 0
    readonly property bool isFront: page.stageId === "front"
    readonly property bool held: !!page.view && page.view.holdId === page.stageId
    readonly property bool morphMode: !!page.view && page.view.morphing
    property bool settled: false

    readonly property var decel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var fadeIn: [0.34, 0.88, 0.34, 1, 1, 1]
    readonly property var fadeOut: [0.3, 0, 0.8, 0.15, 1, 1]

    property bool shown: page.active
    property bool fxOn: false
    property real barAlpha: 1
    property var fxObjs: []
    property real fxClock: 0
    property var fxPlan: null
    property var fxUnits: []
    readonly property bool titleFlying: !!page.view && page.view.running && page.view.flyT < 1
        && (page.view.flyTo === barTitle || page.view.flyFrom === barTitle)

    width: page.parent ? page.parent.width : 0
    height: page.parent ? page.parent.height : 0
    z: page.active ? 2 : 1
    x: page.morphMode ? 0 : page.depth < 0 ? -40 : page.depth > 0 ? 56 : 0
    opacity: page.shown || page.held || page.fxOn ? 1 : 0
    visible: page.opacity > 0.01
    enabled: page.active
    layer.enabled: !page.morphMode && page.opacity > 0.01 && page.opacity < 0.99

    Behavior on x {
        enabled: page.settled && !page.morphMode && !(page.view && page.view.jumping)
        SequentialAnimation {
            PauseAnimation { duration: page.active ? M3Motion.effects.fastDuration : 0 }
            NumberAnimation {
                duration: page.active ? 380 : M3Motion.effects.fastDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: page.active ? page.decel : page.fadeOut
            }
        }
    }

    Behavior on opacity {
        enabled: page.settled && !page.morphMode && !(page.view && page.view.jumping)
        SequentialAnimation {
            PauseAnimation { duration: page.active ? M3Motion.effects.fastDuration : 0 }
            NumberAnimation {
                duration: page.active ? M3Motion.effects.slowDuration : M3Motion.effects.fastDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: page.active ? page.fadeIn : page.fadeOut
            }
        }
    }

    onActiveChanged: {
        if (!page.settled)
            return
        page.startFx()
        page.shown = page.active
    }

    Component.onCompleted: {
        if (page.lazy && page.active && page.view && page.view.morphing && page.view.lastOp === "push") {
            page.settled = true
            page.startFx()
            return
        }
        if (!page.lazy || !page.active || (page.view && page.view.jumping)) {
            page.settled = true
            return
        }
        page.x = 56
        page.opacity = 0
        page.settled = true
        page.x = Qt.binding(() => page.morphMode ? 0 : page.depth < 0 ? -40 : page.depth > 0 ? 56 : 0)
        page.opacity = Qt.binding(() => page.shown || page.held || page.fxOn ? 1 : 0)
    }

    Connections {
        target: page.view
        function onFxDone() { page.clearFx() }
    }

    function startFx() {
        const v = page.view
        if (!v || !v.morphing)
            return
        if (v.lastOp === "push") {
            const o = v.origins[v.current]
            if (page.active)
                page.arrive()
            else if (page.stageId === v.lastFrom)
                page.dissolve(o ? o.item : null)
        } else if (v.lastOp === "pop") {
            const o = v.origins[v.lastFrom]
            if (page.active)
                page.gather(o ? o.item : null)
            else if (page.stageId === v.lastFrom)
                page.depart()
        }
    }

    function units() {
        const out = []
        const kids = column.children
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (k.width > 0 && k.height > 0)
                out.push(k)
        }
        return out
    }

    function focusOf(list, item) {
        let it = item
        while (it && it.parent && it.parent !== column)
            it = it.parent
        const i = it ? list.indexOf(it) : -1
        return i >= 0 ? i : 0
    }

    function ms(v) {
        return M3Motion.scaled(v)
    }

    function fade(delay, dur, rising) {
        const k = Math.min(1, Math.max(0, (page.fxClock - delay) / Math.max(1, dur)))
        const s = k * k * (3 - 2 * k)
        return rising ? s : 1 - s
    }

    function lift(delay, dist) {
        if (dist === 0)
            return 0
        const t = (page.fxClock - delay) / 1000
        if (t <= 0)
            return dist
        const sp = M3Motion.springSpec("default")
        const w = Math.sqrt(sp.stiffness)
        const z = Math.min(0.999, sp.damping)
        const wd = w * Math.sqrt(1 - z * z)
        const p = 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + (z * w / wd) * Math.sin(wd * t))
        return dist * (1 - p)
    }

    function addFade(target, delay, dur, rising) {
        const b = fadeComp.createObject(page, { target: target, delay: delay, dur: dur, rising: rising })
        page.fxObjs.push({ obj: b, target: null })
    }

    function addLift(target, delay, dist) {
        if (dist === 0 || target.transform.length > 0)
            return
        const t = liftComp.createObject(page, { delay: delay, dist: dist })
        target.transform = [t]
        page.fxObjs.push({ obj: t, target: target })
    }

    function begin() {
        page.clearFx()
        page.fxObjs = []
        page.fxClock = Qt.binding(() => page.view ? page.view.clock : 0)
        page.fxOn = true
    }

    function plan(rising, delayOf, dur, liftOf) {
        page.fxPlan = { rising: rising, delayOf: delayOf, dur: dur, liftOf: liftOf }
        const list = page.units()
        page.fxUnits = list
        for (let i = 0; i < list.length; i++)
            page.applyPlan(list[i], i, false)
    }

    function applyPlan(k, i, late) {
        const pl = page.fxPlan
        if (!pl)
            return
        let d = pl.delayOf(i)
        if (late && pl.rising)
            d = Math.max(d, page.fxClock)
        page.addFade(k, late && !pl.rising ? -1 : d, late && !pl.rising ? 1 : pl.dur, pl.rising)
        page.addLift(k, d, pl.liftOf(i))
    }

    function adoptLate() {
        if (!page.fxOn || !page.fxPlan)
            return
        const list = page.units()
        for (let i = 0; i < list.length; i++) {
            if (page.fxUnits.indexOf(list[i]) < 0) {
                page.fxUnits.push(list[i])
                page.applyPlan(list[i], i, true)
            }
        }
    }

    function riseIn(delay) {
        page.begin()
        page.plan(true, i => delay + page.ms(34 * Math.min(i, 7)), page.ms(220), i => 22)
        page.barAlpha = Qt.binding(() => page.fade(delay, page.ms(220), true))
        selfClock.stop()
        selfClock.duration = delay + page.ms(34 * Math.min(Math.max(0, page.fxUnits.length - 1), 7) + 560)
        selfClock.start()
    }

    function arrive() {
        page.begin()
        page.view.flyTo = barTitle
        page.plan(true, i => page.ms(170 + 34 * Math.min(i, 7)), page.ms(200), i => 22)
        page.barAlpha = Qt.binding(() => page.fade(page.ms(90), page.ms(180), true))
    }

    function dissolve(originItem) {
        page.begin()
        const f = page.focusOf(page.units(), originItem)
        page.plan(false, i => page.ms(Math.min(100, 18 * Math.abs(i - f))), page.ms(120), i => 0)
        const bd = page.ms(Math.min(100, 18 * (f + 1)))
        page.barAlpha = Qt.binding(() => page.fade(bd, page.ms(120), false))
    }

    function depart() {
        page.begin()
        page.view.flyFrom = barTitle
        page.plan(false, i => 0, page.ms(110), i => 0)
        page.barAlpha = Qt.binding(() => page.fade(0, page.ms(110), false))
    }

    function gather(originItem) {
        page.begin()
        const f = page.focusOf(page.units(), originItem)
        page.plan(true, i => page.ms(110 + 28 * Math.min(Math.abs(i - f), 8)), page.ms(200), i => i < f ? -14 : i > f ? 14 : 0)
        const bd = page.ms(110 + 28 * Math.min(f + 1, 8))
        page.barAlpha = Qt.binding(() => page.fade(bd, page.ms(200), true))
    }

    function clearFx() {
        selfClock.stop()
        if (!page.fxOn && page.fxObjs.length === 0)
            return
        page.fxOn = false
        for (let i = page.fxObjs.length - 1; i >= 0; i--) {
            const e = page.fxObjs[i]
            try {
                if (e.target)
                    e.target.transform = []
            } catch (err) {}
            try {
                if (e.obj) {
                    if (e.obj.live !== undefined)
                        e.obj.live = false
                    e.obj.destroy()
                }
            } catch (err) {}
        }
        page.fxObjs = []
        page.fxPlan = null
        page.fxUnits = []
        page.barAlpha = 1
    }

    NumberAnimation {
        id: selfClock
        target: page
        property: "fxClock"
        from: 0
        to: selfClock.duration
        easing.type: Easing.Linear
        onFinished: page.clearFx()
    }

    Component {
        id: fadeComp

        QtObject {
            id: fx
            property Item target: null
            property real delay: 0
            property real dur: 150
            property bool rising: true
            property bool live: true
            property Binding bind: Binding {
                target: fx.target
                property: "opacity"
                value: page.fade(fx.delay, fx.dur, fx.rising)
                when: fx.live && fx.target !== null
                restoreMode: Binding.RestoreBindingOrValue
            }
        }
    }

    Component {
        id: liftComp

        Translate {
            property real delay: 0
            property real dist: 0
            y: page.lift(delay, dist)
        }
    }

    RowLayout {
        id: bar
        visible: !page.isFront
        x: Math.round((page.width - column.width) / 2)
        width: column.width
        height: page.isFront ? 0 : 52
        spacing: 10
        opacity: page.barAlpha

        M3IconButton {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            icon: "arrow_back"
            iconSize: 22
            tip: "Back"
            onClicked: if (page.view) page.view.back()
        }

        CustomText {
            id: barTitle
            Layout.fillWidth: true
            content: page.title
            size: 18
            weight: 600
            elide: Text.ElideRight
            opacity: page.titleFlying ? 0 : 1
        }

        CustomText {
            visible: page.aside !== ""
            content: page.aside
            size: 12
            customColor: Colors.outline
        }
    }

    SmoothFlickable {
        id: flick
        anchors.top: bar.visible ? bar.bottom : parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: bar.visible ? 4 : 0
        contentWidth: width
        contentHeight: column.implicitHeight + 28
        wheelStep: 110
        ScrollBar.vertical: CustomScrollBar {}

        GlideHover {
            id: pageGlide
            z: 10
            color: Qt.alpha(Colors.primary, 0.1)
            track: flick.contentHeight + flick.width
        }

        ColumnLayout {
            id: column
            readonly property bool stageDense: !page.isFront
            onChildrenChanged: if (page.fxOn) Qt.callLater(page.adoptLate)
            x: Math.round((flick.width - width) / 2)
            y: 6
            width: Math.min(page.maxWidth, flick.width - 10)
            spacing: 3
        }
    }
}
