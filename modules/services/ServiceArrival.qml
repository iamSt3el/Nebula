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
    property real t: 0
    readonly property bool splashLogin: Quickshell.env("NEBULA_SPLASH") === "1"
    property bool lead: root.splashLogin

    readonly property bool idle: root.phase === 0
    readonly property bool waiting: root.phase === 1
    readonly property bool playing: root.phase === 2
    readonly property string chosen: (SettingsConfig.general?.startupAnimation ?? true) ? "focus" : "off"

    signal previewRequested(bool soft)

    function preview(soft) {
        root.previewRequested(soft === true)
    }

    function hold(soft) {
        clock.stop()
        root.soft = soft === true
        root.lead = !root.soft && root.splashLogin
        root.t = 0
        root.phase = 1
    }

    function play() {
        if (root.phase !== 1)
            return
        if (root.chosen === "off" || (SettingsConfig.general?.motionSpeed ?? "normal") === "off") {
            root.finish()
            return
        }
        root.t = 0
        root.phase = 2
        const d = Motion.duration(root.soft)
        clock.duration = d
        clock.to = d
        clock.restart()
    }

    function finish() {
        clock.stop()
        root.phase = 0
        root.t = 0
    }

    function readRank(x, y, w, h) {
        return Motion.readRank(x, y, w, h)
    }

    function scene() {
        return Motion.scene(root.t, root.soft, root.waiting, root.lead)
    }

    function block(g) {
        return Motion.block(root.t, root.soft, root.waiting, g)
    }

    function widget(g) {
        return Motion.widget(root.t, root.soft, root.waiting, g)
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
