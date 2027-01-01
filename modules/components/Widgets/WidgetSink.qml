pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.modules.utils
import qs.modules.settings
import qs.modules.services

Item {
    id: root

    property string show: ""
    property WallCut cut: null
    property real studio: 0
    property alias sourceComponent: slot.sourceComponent

    readonly property Item host: slot.item
    readonly property real fullW: Math.max(1, GlobalStates.widgetScreenSize.x)
    readonly property real fullH: Math.max(1, GlobalStates.widgetScreenSize.y)
    readonly property var wall: root.cut ? root.cut.wall : null
    readonly property bool editing: GlobalStates.widgetEditMode
    readonly property int pad: 40

    visible: slot.active
    x: root.host ? Math.floor(root.host.x) - root.pad : 0
    y: root.host ? Math.floor(root.host.y) - root.pad : 0
    width: root.host ? root.host.width + 2 * root.pad : 0
    height: root.host ? root.host.height + 2 * root.pad : 0

    readonly property rect box: root.host ? Qt.rect(root.host.x, root.host.y, root.host.width, root.host.height) : Qt.rect(0, 0, 0, 0)
    readonly property var spots: {
        const b = root.box
        if (b.width <= 0 || b.height <= 0)
            return []
        const at = (x0, y0, x1, y1, most) => [(b.x + b.width * x0) / root.fullW, (b.y + b.height * y0) / root.fullH,
                                        (b.x + b.width * x1) / root.fullW, (b.y + b.height * y1) / root.fullH, most]
        const ink = Array.isArray(root.host.handoffParts) ? root.host.handoffParts.filter(p => p.role === "hours" || p.role === "minutes") : []
        if (ink.length > 0) {
            const half = (p, k) => at((p.rect.x + p.rect.width * k / 2) / b.width, p.rect.y / b.height,
                                      (p.rect.x + p.rect.width * (k + 1) / 2) / b.width, (p.rect.y + p.rect.height) / b.height, 0.55)
            return ink.reduce((all, p) => all.concat([half(p, 0), half(p, 1)]), [])
        }
        if (b.width > b.height * 1.2)
            return [0, 1, 2, 3].map(i => at(0.04 + 0.23 * i, 0.16, 0.27 + 0.23 * i, 0.84, 0.55))
        const dial = root.host.sizing === "square"
        const four = [[0.1, 0.1], [0.5, 0.1], [0.1, 0.5], [0.5, 0.5]].map(p => at(p[0], p[1], p[0] + 0.4, p[1] + 0.4, dial ? 0.9 : 0.55))
        return dial ? four.concat([at(0.28, 0.28, 0.72, 0.72, 0.3)]) : four
    }
    readonly property vector4d rest: root.cut ? root.cut.rest : Qt.vector4d(0, 0, 1, 1)
    readonly property var scene: root.cut ? root.cut.scene : null

    property int layerAt: -1
    property bool tucked: false
    property bool near: false
    property real depth: 0.1
    Behavior on depth { NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }

    onSpotsChanged: root.choose()
    onRestChanged: root.choose()
    onSceneChanged: root.choose()
    Component.onCompleted: root.choose()

    function choose() {
        const b = root.host ? Qt.rect(root.host.x - 24, root.host.y - 24, root.host.width + 48, root.host.height + 48) : Qt.rect(0, 0, 0, 0)
        const around = [b.x / root.fullW, b.y / root.fullH, (b.x + b.width) / root.fullW, (b.y + b.height) / root.fullH]
        const c = ServiceWallDepth.pick(root.spots, around, root.rest, root.layerAt)
        root.tucked = c.keep
        root.depth = c.depth
        root.near = c.near
        if (c.layer >= 0)
            root.layerAt = c.layer
    }

    readonly property bool sunk: root.tucked && root.cut !== null && root.cut.ready
    property real keep: root.sunk ? 1 : 0
    Behavior on keep {
        NumberAnimation {
            duration: root.sunk ? 620 : 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }
    property real pickR: root.layerAt === 0 ? 1 : 0
    property real pickG: root.layerAt === 1 ? 1 : 0
    property real pickB: root.layerAt === 2 ? 1 : 0
    Behavior on pickR { enabled: root.keep > 0.02; NumberAnimation { duration: 320 } }
    Behavior on pickG { enabled: root.keep > 0.02; NumberAnimation { duration: 320 } }
    Behavior on pickB { enabled: root.keep > 0.02; NumberAnimation { duration: 320 } }
    readonly property vector4d pick: Qt.vector4d(root.pickR, root.pickG, root.pickB, 0)

    function cutInfo() {
        return root.keep > 0.01 && root.wall && !root.editing
            ? { mask: root.cut.file, view: root.wall.frontView, pick: root.pick, keep: root.keep } : null
    }

    readonly property var room: {
        const b = root.box
        const out = { l: b.x - 8, r: root.fullW - b.x - b.width - 8, t: b.y - 8, b: root.fullH - b.y - b.height - 8 }
        for (const o of WidgetLayout.hosts) {
            if (!o || o === root.host || !o.visible)
                continue
            const level = o.homeY < b.y + b.height - 1 && o.homeY + o.height > b.y + 1
            const above = o.homeX < b.x + b.width - 1 && o.homeX + o.width > b.x + 1
            if (level && o.homeX + o.width <= b.x + 1)
                out.l = Math.min(out.l, b.x - o.homeX - o.width)
            else if (level && o.homeX >= b.x + b.width - 1)
                out.r = Math.min(out.r, o.homeX - b.x - b.width)
            if (above && o.homeY + o.height <= b.y + 1)
                out.t = Math.min(out.t, b.y - o.homeY - o.height)
            else if (above && o.homeY >= b.y + b.height - 1)
                out.b = Math.min(out.b, o.homeY - b.y - b.height)
        }
        return { l: Math.max(0, out.l), r: Math.max(0, out.r), t: Math.max(0, out.t), b: Math.max(0, out.b) }
    }

    function held(at, size, home, before, after) {
        const lo = home - before, hi = home + size.was + after
        if (size.now > hi - lo)
            return (lo + hi - size.now) / 2
        return Math.max(lo, Math.min(hi - size.now, at))
    }

    readonly property bool flows: root.cut !== null && root.cut.flows
    readonly property real zoom: root.flows ? root.wall.camZoom : 1
    readonly property vector2d aim: root.flows ? Qt.vector2d(root.wall.camFx, root.wall.camFy) : Qt.vector2d(0.5, 0.5)
    readonly property vector2d shift: root.flows
        ? Qt.vector2d(root.wall.camSx * root.wall.camShift * root.fullH / root.fullW, root.wall.camSy * root.wall.camShift) : Qt.vector2d(0, 0)
    readonly property point go: {
        if (!root.flows || (root.zoom === 1 && root.shift.x === 0 && root.shift.y === 0))
            return Qt.point(0, 0)
        const b = root.box, z = root.zoom, lag = (root.depth - 0.4) * (root.wall.depthMatch ? root.wall.depthMix : 0)
        const ax = root.aim.x * root.fullW, ay = root.aim.y * root.fullH
        const x = ax + (b.x - root.shift.x * root.fullW * lag - ax) * z
        const y = ay + (b.y - root.shift.y * root.fullH * lag - ay) * z
        const k = Math.min(1, root.wall.cam * 4)
        return Qt.point((root.held(x, { was: b.width, now: b.width * z }, b.x, root.room.l, root.room.r) - b.x) * k + (x - b.x) * (1 - k),
                        (root.held(y, { was: b.height, now: b.height * z }, b.y, root.room.t, root.room.b) - b.y) * k + (y - b.y) * (1 - k))
    }

    transform: [
        Scale {
            origin.x: root.pad
            origin.y: root.pad
            xScale: root.zoom
            yScale: root.zoom
        },
        Translate {
            x: root.go.x
            y: root.go.y
        }
    ]

    layer.enabled: root.keep > 0.001 && !root.editing && root.width > 0
    layer.smooth: true
    layer.effect: ShaderEffect {
        property vector4d rect: Qt.vector4d((root.x + root.pad * (1 - root.zoom) + root.go.x) / root.fullW, (root.y + root.pad * (1 - root.zoom) + root.go.y) / root.fullH,
                                            root.width * root.zoom / root.fullW, root.height * root.zoom / root.fullH)
        property vector4d view: root.wall ? root.wall.frontView : Qt.vector4d(0, 0, 1, 1)
        property vector4d pick: root.pick
        property vector2d aim: root.aim
        property vector2d shift: root.shift
        property real zoom: root.zoom
        property real depthMix: root.cut ? root.cut.mapped : 0
        property real keep: root.keep
        property var mask: root.cut ? root.cut.mask : null
        property var depthTex: root.cut ? root.cut.map : null
        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/wallgap.frag.qsb"))
    }

    Item {
        x: -root.x
        y: -root.y

        Loader {
            id: slot
            active: root.show !== "" && Features.widgetOn(root.show) && (SettingsConfig.widgets[root.show] ?? false)
            onLoaded: slot.item.sink = root
        }
    }

    Loader {
        parent: root.host ?? root
        anchors.fill: parent
        z: 50
        active: root.editing && root.keep > 0.001 && root.host !== null && root.cut !== null && root.cut.picture.status === Image.Ready
        visible: active
        sourceComponent: ShaderEffect {
            property vector4d rect: Qt.vector4d(root.box.x / root.fullW, root.box.y / root.fullH, root.box.width / root.fullW, root.box.height / root.fullH)
            property vector4d view: root.cut.flat
            property vector4d pick: root.pick
            property color tint: Qt.alpha(Colors.scrim, 0.16 * root.studio)
            property real keep: root.keep
            property var wall: root.cut.picture
            property var mask: root.cut.mask
            fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/walledge.frag.qsb"))
        }
    }
}
