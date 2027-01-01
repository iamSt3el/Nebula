pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Widgets

Item {
    id: root

    property var context: null
    property bool preview: false
    property bool exiting: false
    property bool greeter: false
    property var cfg: LockSession.cfg
    property var sources: ({})
    property url desk: ""
    property bool clockFirst: false
    property bool dozing: false

    signal thrown()

    readonly property Item authField: auth
    readonly property real u: Math.min(root.width / 1920, root.height / 1080)
    readonly property real ox: (root.width - 1920 * root.u) / 2
    readonly property real cy: root.height / 2
    readonly property real inset: root.ox + 112 * root.u

    readonly property bool _failed: root.context?.showFailure ?? false
    readonly property bool _busy: root.context?.unlockInProgress ?? false
    readonly property int typed: Math.min(15, root.context?.currentText?.length ?? 0)
    readonly property bool _music: root.cfg.showMusic !== false && !root.greeter
        && ServiceMusic.activePlayer !== null && (ServiceMusic.activeTrack?.title ?? "") !== ""

    readonly property var _io: [0.45, 0.0, 0.2, 1.0]
    readonly property bool _diving: tl.leaving && !root.dozing
    readonly property real _rollIn: tl.seg(0, 1500, root._io)
    readonly property real roll: root._diving ? Math.min(root._rollIn, 1 - tl.out(40, 860, root._io)) : root._rollIn
    readonly property real settled: root.ramp(0.3, 1, root.roll)
    readonly property real orbitIn: tl.span(1150, 700, tl.standard, 0, 260, tl.accel)
    readonly property real sideIn: tl.span(1250, 500, tl.standard, 0, 200, tl.standard)
    readonly property real veil: (root.clockFirst ? tl.seg(0, 300, tl.standard) : 1)
        * (tl.leaving && root.dozing ? 1 - tl.out(0, 400, tl.standard) : 1)

    readonly property real restRadius: 372 * root.u
    readonly property real radius: Math.exp(root.lerp(Math.log(9000 * root.u), Math.log(root.restRadius), root.roll))
    readonly property real globeX: root.lerp(root.width / 2, root.ox + 1372 * root.u, root.settled) + root.shake * root.u + root.lookX * root.settled
    readonly property real globeY: root.cy + root.lookY * root.settled

    property real live: 0
    property real _held: 0
    readonly property real _turned: root.ramp(0.45, 1, root.roll)
    readonly property real _windUp: 0.5 * (1 - tl.seg(0, 1900, tl.decel))
    readonly property real spin: (root._diving ? root._held : root.live - root._windUp) * root._turned

    property real rush: root._busy ? 9 : 1
    Behavior on rush { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }

    property real twinkle: 0
    property real shake: 0
    property real fault: 0
    readonly property color _tone: Qt.tint(Colors.primary, Qt.alpha(Colors.error, root.fault))

    property real lookX: root.preview || !hover.hovered ? 0 : (hover.point.position.x - root.width / 2) * -0.012
    property real lookY: root.preview || !hover.hovered ? 0 : (hover.point.position.y - root.height / 2) * -0.012
    Behavior on lookX { SmoothedAnimation { velocity: -1; duration: 420 } }
    Behavior on lookY { SmoothedAnimation { velocity: -1; duration: 420 } }

    function lerp(a, b, t) {
        return a + (b - a) * t
    }

    function ramp(a, b, v) {
        const t = Math.max(0, Math.min(1, (v - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    onExitingChanged: if (root.exiting) {
        const full = Math.PI * 2
        const s = (root.live - root._windUp) % full
        root._held = s > Math.PI ? s - full : s < -Math.PI ? s + full : s
    }

    function minutesOf(s) {
        const m = /(\d+):(\d+)\s*(AM|PM)/i.exec(s ?? "")
        return m ? (parseInt(m[1]) % 12 + (m[3].toUpperCase() === "PM" ? 12 : 0)) * 60 + parseInt(m[2]) : -1
    }

    readonly property var _astro: !root.greeter && Features.weather ? ServiceWeather.astronomy : null
    readonly property real riseH: { const m = root.minutesOf(root._astro?.sunrise); return m >= 0 ? m / 60 : 6 }
    readonly property real setH: { const m = root.minutesOf(root._astro?.sunset); return m > root.riseH * 60 ? m / 60 : 18 }
    readonly property vector3d sun: {
        const h = LockSession.hour24 + (parseInt(LockSession.minute) || 0) / 60
        const day = root.setH - root.riseH
        const since = (h - root.riseH + 24) % 24
        const a = since < day ? (since / day - 0.5) * Math.PI
                              : (0.5 + (since - day) / (24 - day)) * Math.PI
        return Qt.vector3d(-Math.sin(a) * 1.1, -0.42, Math.cos(a)).normalized()
    }

    property real secs: 0
    readonly property real orbitA: root.secs / 60 * Math.PI * 2 - Math.PI / 2
    NumberAnimation {
        id: secRun
        target: root
        property: "secs"
        to: 60
        onFinished: root.syncSecs()
    }
    function syncSecs() {
        const d = new Date()
        const s = d.getSeconds() + d.getMilliseconds() / 1000
        secRun.stop()
        secRun.from = s
        secRun.duration = Math.max(1, Math.round((60 - s) * 1000))
        secRun.start()
    }
    Component.onCompleted: {
        if (root.preview)
            root.secs = 24
        else
            root.syncSecs()
    }

    Timer {
        id: drift
        property real last: 0
        interval: root.rush > 1.01 ? 16 : 33
        repeat: true
        running: !root.preview && !root.exiting && tl.t >= 1200
        onRunningChanged: drift.last = Date.now()
        onTriggered: {
            const now = Date.now()
            const dt = Math.min(0.2, (now - drift.last) / 1000)
            drift.last = now
            root.live += dt * 0.055 * root.rush * root.ramp(1200, 1900, tl.t)
            root.twinkle = (root.twinkle + dt) % 2900
        }
    }

    Connections {
        target: root.context
        function onFailed() {
            if (root.exiting)
                return
            shakeAnim.restart()
            faultAnim.restart()
            root.thrown()
        }
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: root; property: "shake"; to: 34; duration: 85; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shake"; to: -28; duration: 85; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shake"; to: 20; duration: 85; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shake"; to: -12; duration: 85; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shake"; to: 6; duration: 85; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shake"; to: 0; duration: 85; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
        id: faultAnim
        NumberAnimation { target: root; property: "fault"; to: 1; duration: 60 }
        PauseAnimation { duration: 350 }
        NumberAnimation { target: root; property: "fault"; to: 0; duration: 1500; easing.type: Easing.InOutCubic }
    }

    LockTimeline {
        id: tl
        animated: !root.preview
        exiting: root.exiting
        inMs: 1900
        outMs: 920
    }

    ClockParts { id: clock }
    LockStatusModel { id: status }
    HoverHandler { id: hover }

    Image {
        id: wallImage
        visible: false
        source: WallpaperTheme.wallpaperScreen
        sourceSize.width: root.preview ? 960 : 0
        asynchronous: !deskImage.ready
        cache: true
        mipmap: true
    }

    Image {
        id: deskImage
        readonly property bool ready: deskImage.status === Image.Ready
        visible: false
        source: root.desk
        asynchronous: false
        cache: true
        mipmap: true
    }

    readonly property vector4d _wallMap: {
        const w = root.width
        const h = root.height
        const iw = wallImage.implicitWidth
        const ih = wallImage.implicitHeight
        if (w <= 0 || h <= 0 || iw <= 0 || ih <= 0)
            return Qt.vector4d(0, 0, 1, 1)
        const at = root.sources?.wall ?? null
        const boxX = at ? at.x : 0
        const boxW = at ? at.width : w
        const mode = at ? at.fillMode : Image.PreserveAspectCrop
        const fit = mode === Image.PreserveAspectFit ? Math.min(boxW / iw, h / ih) : Math.max(boxW / iw, h / ih)
        const sw = mode === Image.Stretch ? boxW : iw * fit
        const sh = mode === Image.Stretch ? h : ih * fit
        return Qt.vector4d(((sw - boxW) / 2 - boxX) / sw, (sh - h) / 2 / sh, w / sw, h / sh)
    }

    Rectangle {
        anchors.fill: parent
        color: Colors.surface
        opacity: root.veil
        visible: !globe.visible
    }

    ShaderEffect {
        id: globe
        anchors.fill: parent
        visible: wallImage.status === Image.Ready || deskImage.ready
        opacity: root.veil
        layer.enabled: !root.preview
        blending: root.veil < 1

        property var wall: wallImage
        property var desk: deskImage.ready ? deskImage : wallImage
        property size area: Qt.size(globe.width, globe.height)
        property point centre: Qt.point(root.globeX, root.globeY)
        property real radius: root.radius
        property real restRadius: root.restRadius
        property real roll: root.roll
        property real spin: root.spin
        property real ring: root.orbitIn
        property real unit: root.u
        property real clockTime: root.twinkle
        property real fault: root.fault
        property real deskOn: deskImage.ready && (!root.clockFirst || root._diving) ? 1 : 0
        property vector4d wallMap: root._wallMap
        property vector3d sun: root.sun
        property color cSurface: Colors.surface
        property color cLow: Colors.surfaceContainerLowest
        property color cLine: Colors.outline
        property color cAir: LockSession.light ? Colors.primaryContainer : Colors.primary
        property color cGlow: Colors.primaryContainer
        property color cLight: LockSession.light ? Colors.inversePrimary : Colors.primary
        property color cError: Colors.error

        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/planet.frag.qsb"))
    }

    Item {
        x: root.globeX
        y: root.globeY
        opacity: root.orbitIn
        visible: opacity > 0

        LockOrbiter {
            phase: root.orbitA
            orbit: root.radius * 1.5
            radius: root.radius
            size: 34 * root.u
            rim: 4 * root.u
            color: root._tone
        }

        Repeater {
            model: 15

            delegate: LockOrbiter {
                id: sat
                required property int index
                readonly property bool on: sat.index < root.typed
                property real fade: 0

                phase: root.orbitA - 0.3 - sat.index * 0.17
                reach: 0.5
                orbit: root.radius * 1.5
                radius: root.radius
                size: 18 * root.u
                rim: 3 * root.u
                color: root._tone
                opacity: sat.fade
                visible: sat.fade > 0

                onOnChanged: {
                    fling.stop()
                    if (sat.on) {
                        land.stop()
                        sat.reach = 0.5
                        launch.start()
                    } else {
                        launch.stop()
                        land.start()
                    }
                }

                Connections {
                    target: root
                    function onThrown() {
                        if (sat.fade <= 0.01)
                            return
                        launch.stop()
                        land.stop()
                        fling.start()
                    }
                }

                ParallelAnimation {
                    id: launch
                    NumberAnimation { target: sat; property: "reach"; to: 1; duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    NumberAnimation { target: sat; property: "fade"; to: 1; duration: 220 }
                }
                ParallelAnimation {
                    id: land
                    NumberAnimation { target: sat; property: "reach"; to: 0.55; duration: 340; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1] }
                    NumberAnimation { target: sat; property: "fade"; to: 0; duration: 300 }
                }
                ParallelAnimation {
                    id: fling
                    NumberAnimation { target: sat; property: "reach"; to: 2.4 + (sat.index % 3) * 0.35; duration: 1100; easing.type: Easing.OutCubic }
                    NumberAnimation { target: sat; property: "fade"; to: 0; duration: 900; easing.type: Easing.InQuad }
                }
            }
        }
    }

    TextMetrics {
        id: timeSpan
        font.family: SettingsConfig.general.displayFont ?? "Titan One"
        font.pixelSize: 100
        text: "00:00"
    }

    LockPart {
        line: tl
        visible: root.cfg.showDate !== false
        x: root.inset
        y: root.cy - 190 * root.u
        at: 1050
        dur: 620
        curve: tl.decel
        dy: 34 * root.u

        CustomText {
            content: clock.weekday + ", " + clock.day + " " + clock.month
            size: Math.round(40 * root.u)
            weight: 500
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
        }
    }

    LockPart {
        line: tl
        x: root.inset - 10 * root.u
        y: Math.round(root.cy - height / 2 + 8 * root.u)
        at: 1050
        dur: 620
        curve: tl.decel
        dy: 34 * root.u

        LockTimeText {
            hour: clock.hourPad
            minute: clock.minute
            color: Colors.surfaceText
            family: SettingsConfig.general.displayFont ?? "Titan One"
            pixelSize: Math.round(Math.min(252, 74000 / Math.max(1, timeSpan.width)) * root.u)
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
        }
    }

    LockPart {
        line: tl
        x: root.inset
        y: root.cy + 150 * root.u
        at: 1120
        dur: 620
        curve: tl.decel
        dy: 34 * root.u

        CustomText {
            id: hint
            readonly property string wanted: root._busy ? "Checking…"
                : root._failed ? ((root.context?.failedAttempts ?? 0) > 1 ? "Wrong password, attempt " + root.context.failedAttempts : "Wrong password")
                : (root.context?.capsLockOn ?? false) ? "Caps Lock is on"
                : root.typed > 0 ? ""
                : "Type your password"
            property string shown: ""
            property bool bad: false

            content: hint.shown
            size: Math.round(32 * root.u)
            weight: hint.bad ? 600 : 400
            customColor: hint.bad ? Colors.error : Colors.surfaceVariantText
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering

            function take() {
                hint.shown = hint.wanted
                hint.bad = root._failed && !root._busy
            }
            Component.onCompleted: hint.take()
            onWantedChanged: if (hint.shown !== hint.wanted) swap.restart()

            SequentialAnimation {
                id: swap
                NumberAnimation { target: hint; property: "opacity"; to: 0; duration: 80 }
                ScriptAction { script: hint.take() }
                NumberAnimation { target: hint; property: "opacity"; to: 1; duration: 180 }
            }
        }
    }

    Item {
        id: auth
        readonly property alias input: pass

        TextInput {
            id: pass
            echoMode: TextInput.NoEcho
            cursorVisible: false
            enabled: !root._busy && !root.exiting
            onTextChanged: if (root.context && root.context.currentText !== text) root.context.currentText = text
            onAccepted: if (root.context) root.context.tryUnlock()
        }

        Connections {
            target: root.context
            function onCurrentTextChanged() {
                if (pass.text !== root.context.currentText)
                    pass.text = root.context.currentText
            }
        }
    }

    LockChips {
        visible: root.cfg.showStatus !== false && !root.greeter
        x: root.inset - 18 * root.u
        y: 64 * root.u + (60 * root.u - height) / 2
        opacity: root.sideIn
        u: root.u
        entries: status.entries
        limit: 4
        plate: "transparent"
        spacing: 0
    }

    LockPowerActions {
        visible: root.cfg.showPower !== false
        x: root.width - width - 64 * root.u
        y: 64 * root.u
        opacity: root.sideIn
        variant: "icons"
        box: 60 * root.u
        iconPx: Math.round(24 * root.u)
        spacing: 10 * root.u
        plate: Colors.surfaceContainerHigh
        plateHover: Colors.surfaceContainerHighest
    }

    LockWho {
        x: root.inset
        y: root.height - height - 64 * root.u
        opacity: root.sideIn
        u: root.u
        box: 64
        cfg: root.cfg
        greeter: root.greeter
        preview: root.preview
    }

    LockMusicPill {
        visible: root._music
        x: root.width - width - 64 * root.u
        y: root.height - height - 64 * root.u
        opacity: root.sideIn
        u: root.u
    }
}
