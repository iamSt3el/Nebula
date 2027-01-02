import QtQuick
import qs.modules.settings
import qs.modules.utils

Item {
    id: view

    readonly property bool isStageView: true
    property real cardWidth: 680
    property var stack: ["front"]
    readonly property string current: view.stack[view.stack.length - 1]

    property var origins: ({})
    property string lastOp: ""
    property string lastFrom: ""
    property bool morphing: false
    property string holdId: ""
    property bool jumping: false
    property int returnTo: -1

    property real clock: 0
    property bool running: false
    property real flyT: 0
    property Item flyFrom: null
    property Item flyTo: null
    property Item flyHide: null
    property var flyStart: null

    signal fxDone()

    function push(stageId, originItem) {
        if (!stageId || stageId === view.current)
            return
        if (view.stack.length === 1)
            view.returnTo = -1
        const carry = view.carryPoint()
        view.finish()
        const o = view.captureOrigin(originItem ?? null)
        const next = Object.assign({}, view.origins)
        next[stageId] = o
        view.origins = next
        view.morphing = o !== null && o.title !== null
        view.holdId = view.morphing ? view.current : ""
        view.flyFrom = view.morphing ? o.title : null
        view.flyHide = view.flyFrom
        view.flyTo = null
        view.lastOp = "push"
        view.lastFrom = view.current
        view.stack = view.stack.concat([stageId])
        view.flyStart = carry
        if (view.morphing)
            view.begin(M3Motion.scaled(820))
    }

    function back() {
        if (view.stack.length === 2 && view.returnTo >= 0) {
            const to = view.returnTo
            view.returnTo = -1
            GlobalStates.showSettings(to)
            return
        }
        if (view.stack.length > 1)
            view.leave(view.stack.slice(0, -1))
    }

    function home() {
        view.returnTo = -1
        if (view.stack.length > 1)
            view.leave(["front"])
    }

    function leave(next) {
        const carry = view.carryPoint()
        view.finish()
        const from = view.current
        const o = view.origins[from]
        view.morphing = next.length === view.stack.length - 1 && !!o && !!o.item && !!o.title
        view.holdId = view.morphing ? from : ""
        view.flyFrom = null
        view.flyTo = view.morphing ? o.title : null
        view.flyHide = view.flyTo
        view.lastOp = "pop"
        view.lastFrom = from
        view.stack = next
        view.flyStart = carry
        if (view.morphing)
            view.begin(M3Motion.scaled(640))
    }

    function begin(total) {
        clockAnim.stop()
        flyAnim.stop()
        view.clock = 0
        view.flyT = 0
        view.running = true
        clockAnim.duration = Math.max(1, total)
        flyAnim.duration = M3Motion.scaled(view.lastOp === "push" ? 460 : 420)
        clockAnim.start()
        if (view.flyFrom && view.flyTo)
            flyAnim.start()
        else
            view.flyT = 1
    }

    function carryPoint() {
        if (!flyer.visible || !flyer.a || !flyer.b || !view.flyFrom || !view.flyTo)
            return null
        return {
            x: flyer.mix(flyer.a.x, flyer.b.x),
            y: flyer.mix(flyer.a.y, flyer.b.y),
            px: flyer.mix(view.flyFrom.font.pixelSize, view.flyTo.font.pixelSize),
            text: view.flyTo.text
        }
    }

    function finish() {
        if (!view.running)
            return
        clockAnim.stop()
        flyAnim.stop()
        view.running = false
        view.flyT = 1
        view.holdId = ""
        view.flyFrom = null
        view.flyTo = null
        view.flyHide = null
        view.flyStart = null
        view.fxDone()
    }

    function hasStage(stageId) {
        const kids = view.children
        for (let i = 0; i < kids.length; i++)
            if (kids[i].stageId === stageId)
                return true
        return false
    }

    function takePending() {
        const want = GlobalStates.settingsStage
        if (want === "" || !view.hasStage(want))
            return
        const from = GlobalStates.settingsFrom
        GlobalStates.settingsFrom = -1
        GlobalStates.settingsStage = ""
        view.show(want)
        view.returnTo = view.stack.length === 2 ? from : -1
    }

    function show(want) {
        if (want === view.current || !(want === "front" || view.hasStage(want)))
            return
        view.finish()
        view.lastOp = "push"
        view.lastFrom = "front"
        view.jumping = true
        view.stack = want === "front" ? ["front"] : ["front", want]
        view.jumping = false
    }

    Component.onCompleted: Qt.callLater(view.takePending)

    Connections {
        target: GlobalStates
        function onSettingsStageChanged() { view.takePending() }
    }

    function activePage() {
        const kids = view.children
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            const pg = k.isStageLazy ? k.item : k
            if (pg && pg.stageId === view.current && pg.riseIn !== undefined)
                return pg
        }
        return null
    }

    function riseIn(delay) {
        view.takePending()
        const pg = view.activePage()
        if (!pg)
            return false
        pg.riseIn(delay)
        return true
    }

    function depthOf(stageId) {
        if (stageId === view.current)
            return 0
        return view.stack.indexOf(stageId) >= 0 ? -1 : 1
    }

    function captureOrigin(item) {
        const src = item ?? view.itemAtPointer()
        if (!src || src.width < 8 || src.height < 8)
            return null
        return { item: src, title: src.morphTitle ?? view.firstText(src, 0) }
    }

    function firstText(it, depth) {
        if (!it || depth > 12)
            return null
        const kids = it.children
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (!k.visible || k.opacity <= 0.01)
                continue
            if (k.font !== undefined && typeof k.text === "string" && k.text.trim() !== ""
                    && k.font.family !== IconFont.family && k.font.family !== IconFont.filledFamily)
                return k
            const deep = view.firstText(k, depth + 1)
            if (deep)
                return deep
        }
        return null
    }

    function itemAtPointer() {
        if (!pointer.hovered)
            return null
        const pt = pointer.point.position
        let it = view
        let pick = null
        for (let guard = 0; guard < 40; guard++) {
            const p = view.mapToItem(it, pt.x, pt.y)
            const c = view.hitChild(it, p.x, p.y)
            if (!c)
                break
            if (!pick && c.height <= 240 && c.width >= 120 && c.width <= view.width)
                pick = c
            it = c
        }
        return pick
    }

    function hitChild(it, x, y) {
        const kids = it.children
        let best = null
        let bz = -Infinity
        for (let i = kids.length - 1; i >= 0; i--) {
            const k = kids[i]
            if (!k.visible || k.opacity <= 0.01 || k.enabledGlide !== undefined || k === flyer)
                continue
            if (k.isStageLazy && !(k.item && k.item.visible))
                continue
            if (x >= k.x && y >= k.y && x < k.x + k.width && y < k.y + k.height && k.z > bz) {
                best = k
                bz = k.z
            }
        }
        return best
    }

    anchors.fill: parent
    clip: true

    HoverHandler {
        id: pointer
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.BackButton
        onClicked: view.back()
    }

    Binding {
        target: view.flyHide
        property: "opacity"
        value: 0
        when: view.running && view.flyHide !== null && view.flyT < 1
        restoreMode: Binding.RestoreBindingOrValue
    }

    NumberAnimation {
        id: clockAnim
        target: view
        property: "clock"
        from: 0
        to: clockAnim.duration
        easing.type: Easing.Linear
        onFinished: view.finish()
    }

    NumberAnimation {
        id: flyAnim
        target: view
        property: "flyT"
        from: 0
        to: 1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
    }

    Item {
        id: flyer
        z: 100
        anchors.fill: parent
        visible: view.running && view.flyFrom !== null && view.flyTo !== null && view.flyT < 1

        readonly property real t: view.flyT
        readonly property var a: {
            const s = view.flyFrom
            if (!s || flyer.t < 0)
                return null
            const c = view.flyStart
            if (c && c.text === s.text)
                return { x: c.x, y: c.y }
            const p = s.mapToItem(view, 0, 0)
            return { x: p.x, y: p.y + s.baselineOffset }
        }
        readonly property var b: {
            const d = view.flyTo
            if (!d || flyer.t < 0)
                return null
            const p = d.mapToItem(view, 0, 0)
            return { x: p.x, y: p.y + d.baselineOffset }
        }

        function mix(u, v) {
            return u + (v - u) * flyer.t
        }

        function tone(c1, c2) {
            return Qt.rgba(flyer.mix(c1.r, c2.r), flyer.mix(c1.g, c2.g), flyer.mix(c1.b, c2.b), flyer.mix(c1.a, c2.a))
        }

        Repeater {
            model: view.flyFrom && view.flyTo && view.flyFrom.text !== view.flyTo.text ? 2 : 1

            Text {
                required property int index
                readonly property Item src: index === 0 ? view.flyFrom : view.flyTo
                visible: flyer.a !== null && flyer.b !== null && src !== null
                text: src ? src.text : ""
                renderType: Text.QtRendering
                font.family: view.flyFrom ? view.flyFrom.font.family : ""
                font.pixelSize: view.flyFrom && view.flyTo ? flyer.mix(view.flyStart && view.flyStart.text === view.flyFrom.text ? view.flyStart.px : view.flyFrom.font.pixelSize, view.flyTo.font.pixelSize) : 14
                font.weight: view.flyFrom && view.flyTo ? Math.round(flyer.mix(view.flyFrom.font.weight, view.flyTo.font.weight)) : 400
                color: view.flyFrom && view.flyTo ? flyer.tone(view.flyFrom.color, view.flyTo.color) : "white"
                opacity: index === 0 && view.flyFrom && view.flyTo && view.flyFrom.text !== view.flyTo.text
                    ? 1 - Math.min(1, Math.max(0, (flyer.t - 0.25) / 0.4))
                    : index === 1 ? Math.min(1, Math.max(0, (flyer.t - 0.25) / 0.4)) : 1
                x: flyer.a && flyer.b ? flyer.mix(flyer.a.x, flyer.b.x) : 0
                y: flyer.a && flyer.b ? flyer.mix(flyer.a.y, flyer.b.y) - baselineOffset : 0
            }
        }
    }
}
