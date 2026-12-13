pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.modules.settings
import "ArrivalMotion.js" as Motion

Singleton {
    id: root

    property int phase: 1
    property bool soft: false
    property string style: "unroll"
    property real t: 0
    property var targets: ({})
    readonly property bool splashLogin: Quickshell.env("NEBULA_SPLASH") === "1"
    property bool lead: root.splashLogin

    readonly property bool idle: root.phase === 0
    readonly property bool waiting: root.phase === 1
    readonly property bool playing: root.phase === 2
    readonly property var styles: Motion.styles
    readonly property string chosen: {
        const g = SettingsConfig.general
        if (!(g?.startupAnimation ?? true))
            return "off"
        const s = g?.startupStyle ?? "unroll"
        return Motion.styles.indexOf(s) >= 0 ? s : "unroll"
    }
    readonly property string pending: root.chosen === "off" ? "unroll" : root.chosen

    signal collect()
    signal previewRequested(bool soft)

    function preview(soft) {
        root.previewRequested(soft === true)
    }

    function hold(soft) {
        clock.stop()
        root.soft = soft === true
        root.lead = !root.soft && root.splashLogin
        root.style = root.pending
        root.t = 0
        root.targets = ({})
        root.phase = 1
    }

    function play() {
        if (root.phase !== 1)
            return
        if (root.chosen === "off" || (SettingsConfig.general?.motionSpeed ?? "normal") === "off") {
            root.finish()
            return
        }
        root.style = root.chosen
        root.collect()
        root.t = 0
        root.phase = 2
        const d = Motion.duration(root.style, root.soft)
        clock.duration = d
        clock.to = d
        clock.restart()
    }

    function finish() {
        clock.stop()
        root.phase = 0
        root.t = 0
        root.targets = ({})
    }

    function setTargets(name, kind, list) {
        const m = Object.assign({}, root.targets)
        const e = Object.assign({}, m[name] ?? {})
        e[kind] = list
        m[name] = e
        root.targets = m
    }

    function angleRank(x, y, w, h) {
        return Motion.angleRank(x, y, w, h)
    }

    function readRank(x, y, w, h) {
        return Motion.readRank(x, y, w, h)
    }

    function scene() {
        return Motion.scene(root.style, root.t, root.soft, root.waiting, root.lead)
    }

    function block(g) {
        return Motion.block(root.style, root.t, root.soft, root.waiting, g)
    }

    function widget(g) {
        return Motion.widget(root.style, root.t, root.soft, root.waiting, g)
    }

    function seeds(name, w, h) {
        const e = root.targets[name] ?? {}
        return Motion.seeds(root.t, root.soft, (e.blocks ?? []).concat(e.widgets ?? []), w, h)
    }

    NumberAnimation {
        id: clock
        target: root
        property: "t"
        from: 0
        to: 2300
        onFinished: root.finish()
    }

    Timer {
        interval: 12000
        running: root.phase === 1
        onTriggered: root.finish()
    }
}
