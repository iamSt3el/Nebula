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

    readonly property Item authField: auth
    readonly property real u: Math.min(root.width / 1920, root.height / 1080)
    readonly property real edge: 64 * root.u

    readonly property bool _failed: root.context?.showFailure ?? false
    readonly property bool _busy: root.context?.unlockInProgress ?? false
    readonly property int typed: Math.min(15, root.context?.currentText?.length ?? 0)
    readonly property bool _music: root.cfg.showMusic !== false && !root.greeter
        && ServiceMusic.activePlayer !== null && (ServiceMusic.activeTrack?.title ?? "") !== ""

    readonly property real cell: Math.max(1, Math.sqrt(root.width * root.height / (root.preview ? 5184 : 14400)))
    readonly property int cols: Math.max(1, Math.ceil(root.width / root.cell - 0.01))
    readonly property int rows: Math.max(1, Math.ceil(root.height / root.cell - 0.01))
    readonly property real keyY: Math.floor(root.rows * 0.775) + 0.5

    readonly property var _io: [0.45, 0.0, 0.2, 1.0]
    readonly property bool _sinking: tl.leaving && !root.dozing
    readonly property real rise: tl.seg(120, 1300, tl.spring) * (root._sinking ? 1 - tl.out(40, 660, root._io) : 1)
    readonly property real mix: tl.seg(0, 420, tl.standard)
        * (!tl.leaving ? 1 : root.dozing ? 1 - tl.out(0, 400, tl.standard) : 1 - tl.out(520, 360, tl.standard))
    readonly property real sideIn: tl.span(1200, 600, tl.standard, 0, 200, tl.standard)

    property real leanX: 1.7
    property real leanY: -3.8
    property real pokeX: root.cols / 2
    property real pokeY: root.rows / 2
    property real press: 0
    property bool poking: false
    property point _last: Qt.point(-1, -1)

    property var waves: []
    readonly property var _still: Qt.vector4d(0, 0, 0, 0)
    property bool lively: false
    property real clockTime: 0
    property bool swaying: true
    property real sway: root.swaying ? 1 : 0
    Behavior on sway { NumberAnimation { duration: 4000; easing.type: Easing.InOutSine } }

    property real rattle: 0
    property real seed: 0
    property real fault: 0

    function hit(x, y, a) {
        if (root.preview)
            return
        root.waves = root.waves.concat([Qt.vector4d(x, y, 0, a)]).slice(-6)
        root.stir()
    }

    function stir() {
        root.swaying = true
        restTimer.restart()
        root.lively = true
    }

    function tick(dt) {
        root.clockTime += dt
        const over = root.poking && !root.exiting
        const mx = over ? (root._last.x - root.width / 2) / root.cell : 0
        const my = over ? (root._last.y - root.height / 2) / root.cell : 0
        const tx = 1.7 - mx * 0.035 + Math.sin(root.clockTime / 2.6) * 1.35 * root.sway
        const ty = -3.8 - my * 0.028 + Math.cos(root.clockTime / 3.1) * 0.7 * root.sway
        const k = 1 - Math.exp(-dt * 4)
        root.leanX += (tx - root.leanX) * k
        root.leanY += (ty - root.leanY) * k

        root.press += ((over ? 1 : 0) - root.press) * Math.min(1, dt * 7)
        if (over) {
            const g = root.press < 0.03 ? 1 : 1 - Math.exp(-dt * 14)
            root.pokeX += (root._last.x / root.cell - root.pokeX) * g
            root.pokeY += (root._last.y / root.cell - root.pokeY) * g
        }

        if (root.waves.length > 0) {
            const fall = Math.exp(-dt * 2.4)
            root.waves = root.waves.map(w => Qt.vector4d(w.x, w.y, w.z + dt * 96, w.w * fall)).filter(w => w.w > 0.015)
        }
        root.lively = root.waves.length > 0 || root.poking || root.press > 0.004
            || Math.abs(tx - root.leanX) + Math.abs(ty - root.leanY) > 0.3
        if (!root.lively && root.press !== 0)
            root.press = 0
    }

    FrameAnimation {
        running: !root.preview && root.lively
        onTriggered: root.tick(Math.min(0.05, frameTime))
    }

    Timer {
        interval: 33
        repeat: true
        running: !root.preview && !root.lively && !root.exiting && root.sway > 0
        onTriggered: root.tick(0.033)
    }

    Timer {
        id: restTimer
        interval: 45000
        onTriggered: root.swaying = false
    }

    Timer {
        id: liftOff
        interval: 1800
        onTriggered: root.poking = false
    }

    Timer {
        interval: 460
        repeat: true
        triggeredOnStart: true
        running: root._busy && !root.exiting && !root.preview
        onTriggered: root.hit(root.cols / 2, root.keyY, 0.4)
    }

    HoverHandler {
        id: hover
        enabled: !root.preview
        onPointChanged: {
            const p = hover.point.position
            const seen = root._last.x >= 0
            const far = Math.abs(p.x - root._last.x) + Math.abs(p.y - root._last.y)
            if (seen && far < 3)
                return
            root._last = p
            if (!seen || root.exiting)
                return
            root.poking = true
            liftOff.restart()
            root.stir()
        }
    }

    onTypedChanged: if (root.typed > 0 && !root.exiting)
        root.hit(root.cols / 2 + (root.typed - 1) * 3.5, root.keyY, 0.45)

    onExitingChanged: if (root.exiting)
        root.poking = false

    Component.onCompleted: {
        root._built = true
        if (!root.preview)
            root.stir()
    }

    Connections {
        target: root.context
        function onFailed() {
            if (root.exiting)
                return
            rattleAnim.restart()
            faultAnim.restart()
        }
    }

    ParallelAnimation {
        id: rattleAnim
        NumberAnimation { target: root; property: "rattle"; from: 1; to: 0; duration: 800; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1] }
        NumberAnimation { target: root; property: "seed"; from: 1; to: 19; duration: 800 }
    }

    SequentialAnimation {
        id: faultAnim
        NumberAnimation { target: root; property: "fault"; to: 1; duration: 60 }
        PauseAnimation { duration: 640 }
        NumberAnimation { target: root; property: "fault"; to: 0; duration: 900; easing.type: Easing.InOutCubic }
    }

    LockTimeline {
        id: tl
        animated: !root.preview
        exiting: root.exiting
        inMs: 1900
        outMs: 920
    }

    property bool _built: false
    property bool _linked: false

    Connections {
        target: root.Window.window
        enabled: root._built && !root._linked
        function onFrameSwapped() { root._linked = true }
    }

    ClockParts { id: clock }
    LockStatusModel { id: status }

    readonly property var _wall: root.sources?.wall ?? null

    Image {
        x: root._wall ? root._wall.x : 0
        width: root._wall ? root._wall.width : root.width
        height: root.height
        fillMode: root._wall ? root._wall.fillMode : Image.PreserveAspectCrop
        visible: board.opacity < 1 && !deskImage.ready && !root.clockFirst
        source: WallpaperTheme.wallpaperScreen
        sourceSize.width: root.preview ? 960 : 0
        asynchronous: true
        cache: true
    }

    Image {
        id: deskImage
        readonly property bool ready: deskImage.status === Image.Ready
        anchors.fill: parent
        visible: board.opacity < 1 && deskImage.ready && (!root.clockFirst || root._sinking)
        source: root.desk
        asynchronous: false
        cache: true
    }

    Item {
        id: toneMap
        width: root.cols
        height: root.rows
        visible: false
        layer.enabled: true
        layer.textureSize: Qt.size(root.cols, root.rows)
        layer.smooth: true

        Image {
            id: toneImage
            x: (root._wall ? root._wall.x : 0) / root.cell
            width: (root._wall ? root._wall.width : root.width) / root.cell
            height: root.height / root.cell
            fillMode: root._wall ? root._wall.fillMode : Image.PreserveAspectCrop
            source: WallpaperTheme.wallpaperScreen
            sourceSize.width: root.preview ? 960 : 0
            asynchronous: !deskImage.ready
            cache: true
            mipmap: true
        }
    }

    Item {
        id: depthMap
        width: root.cols
        height: root.rows
        visible: false
        layer.enabled: true
        layer.textureSize: Qt.size(root.cols, root.rows)

        Image {
            id: depthImage
            x: toneImage.x
            width: toneImage.width
            height: toneImage.height
            fillMode: toneImage.fillMode
            source: WallpaperTheme.depthMap
            asynchronous: true
            cache: true
            mipmap: true
        }
    }

    Item {
        id: markMap
        width: root.cols
        height: root.rows
        visible: false
        layer.enabled: true
        layer.textureSize: Qt.size(root.cols, root.rows)

        LockPinClock {
            anchors.fill: parent
            time: clock.hourPad + ":" + clock.minute
            animated: !root.preview
            raised: tl.t >= 900
            strength: root._sinking ? 1 - tl.out(0, 320, tl.standard) : 1
            onRaisedChanged: if (raised) root.hit(root.cols / 2, root.rows * 0.48, 0.7)
            onChanged: (x, y) => root.hit(x, y, 0.8)
        }

        Repeater {
            model: 15

            delegate: Rectangle {
                id: key
                required property int index
                readonly property bool on: key.index < root.typed && !root.exiting
                property real at: root.cols / 2 + (key.index - (Math.max(1, root.typed) - 1) / 2) * 7
                property real up: 0
                Behavior on at { enabled: key.up > 0.02; NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] } }

                x: Math.floor(key.at) + 0.5 - width / 2
                y: root.keyY - height / 2
                width: 5.2
                height: 5.2
                radius: 2.6
                antialiasing: true
                opacity: key.up > 0.001 ? 1 : 0
                color: Qt.rgba(0, 0, Math.max(0, Math.min(1, key.up * 0.7)), 1)

                onOnChanged: {
                    bounce.stop()
                    bounce.to = key.on ? 1 : 0
                    bounce.duration = key.on ? 420 : 260
                    bounce.easing.bezierCurve = key.on ? [0.38, 1.45, 0.22, 1.0, 1, 1] : [0.3, 0.0, 0.8, 0.15, 1, 1]
                    bounce.start()
                }
                NumberAnimation {
                    id: bounce
                    target: key
                    property: "up"
                    easing.type: Easing.BezierSpline
                }
            }
        }
    }

    ShaderEffect {
        id: heights
        width: root.cols
        height: root.rows
        visible: false
        blending: false
        layer.enabled: true
        layer.textureSize: Qt.size(root.cols, root.rows)
        layer.format: ShaderEffectSource.RGBA16F

        property var depth: root._linked ? depthMap : null
        property var tone: root._linked ? toneMap : null
        property var marks: root._linked ? markMap : null
        property size grid: Qt.size(root.cols, root.rows)
        property point poke: Qt.point(root.pokeX, root.pokeY)
        property real press: root.press
        property real rise: root.rise
        property real rattle: root.rattle
        property real seed: root.seed
        property real relief: depthImage.status === Image.Ready ? 1 : 0
        Behavior on relief { enabled: !root.preview; NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }
        property vector4d wave0: root.waves[0] ?? root._still
        property vector4d wave1: root.waves[1] ?? root._still
        property vector4d wave2: root.waves[2] ?? root._still
        property vector4d wave3: root.waves[3] ?? root._still
        property vector4d wave4: root.waves[4] ?? root._still
        property vector4d wave5: root.waves[5] ?? root._still

        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/pinheight.frag.qsb"))
    }

    ShaderEffect {
        id: board
        anchors.fill: parent
        visible: opacity > 0 && root._linked && toneImage.status === Image.Ready
        opacity: root.mix
        blending: root.mix < 1

        property var pins: root._linked ? heights : null
        property var tone: root._linked ? toneMap : null
        property size span: Qt.size(root.width / root.cell, root.height / root.cell)
        property size grid: Qt.size(root.cols, root.rows)
        property point lean: Qt.point(root.leanX, root.leanY)
        property real fault: root.fault
        property real night: LockSession.light ? 0 : 1
        property color cClock: Colors.primary
        property color cKey: Colors.tertiary
        property color cError: Colors.error
        property color cBoard: Colors.surfaceContainerLowest

        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/pins.frag.qsb"))
    }

    Column {
        x: root.edge
        y: root.edge
        spacing: 12 * root.u
        opacity: root.sideIn

        Rectangle {
            visible: root.cfg.showDate !== false
            width: dateText.implicitWidth + 56 * root.u
            height: 72 * root.u
            radius: height / 2
            color: Colors.surfaceContainer

            CustomText {
                id: dateText
                anchors.centerIn: parent
                content: clock.weekday + ", " + clock.day + " " + clock.month
                size: Math.round(32 * root.u)
                weight: 500
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
        }

        LockChips {
            visible: root.cfg.showStatus !== false && !root.greeter
            u: root.u
            entries: status.entries
            limit: 4
            spacing: 8 * root.u
        }
    }

    LockPowerActions {
        visible: root.cfg.showPower !== false
        x: root.width - width - root.edge
        y: root.edge
        opacity: root.sideIn
        variant: "icons"
        box: 72 * root.u
        iconPx: Math.round(28 * root.u)
        spacing: 10 * root.u
    }

    Rectangle {
        x: root.edge
        y: root.height - height - root.edge
        width: who.width + 40 * root.u
        height: 80 * root.u
        radius: height / 2
        color: Colors.surfaceContainer
        opacity: root.sideIn

        LockWho {
            id: who
            x: 10 * root.u
            anchors.verticalCenter: parent.verticalCenter
            u: root.u
            box: 60
            cfg: root.cfg
            greeter: root.greeter
            preview: root.preview
        }
    }

    Rectangle {
        id: hintPlate
        readonly property bool shown: hint.shown !== ""
        x: (root.width - width) / 2
        y: root.height - height - root.edge
        width: hint.implicitWidth + 64 * root.u
        height: 80 * root.u
        radius: height / 2
        color: Colors.surfaceContainer
        opacity: root.sideIn * hint.opacity * (hintPlate.shown ? 1 : 0)
        visible: opacity > 0

        CustomText {
            id: hint
            readonly property string wanted: root._busy ? "Checking…"
                : root._failed ? ((root.context?.failedAttempts ?? 0) > 1 ? "Wrong password, attempt " + root.context.failedAttempts : "Wrong password")
                : (root.context?.capsLockOn ?? false) ? "Caps Lock is on"
                : root.typed > 0 ? ""
                : "Type your password"
            property string shown: ""
            property bool bad: false

            anchors.centerIn: parent
            content: hint.shown
            size: Math.round(28 * root.u)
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

    LockMusicPill {
        visible: root._music
        x: root.width - width - root.edge
        y: root.height - height - root.edge
        opacity: root.sideIn
        color: Colors.surfaceContainer
        u: root.u * 1.25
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
}
