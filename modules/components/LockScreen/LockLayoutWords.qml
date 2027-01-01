pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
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
    property bool handoff: false
    property real handoffReveal: 1
    property bool handoffDate: false
    property var handoffRoles: []

    readonly property Item authField: auth
    readonly property bool fieldGate: !root.preview
    property bool fieldOpen: false

    readonly property real u: Math.min(root.width / 1920, root.height / 1080)
    readonly property real edge: 96 * root.u
    readonly property bool _busy: root.context?.unlockInProgress ?? false
    readonly property bool _failed: root.context?.showFailure ?? false
    readonly property bool _typed: (root.context?.currentText ?? "") !== ""
    readonly property bool _music: root.cfg.showMusic !== false && !root.greeter
        && ServiceMusic.activePlayer !== null && (ServiceMusic.activeTrack?.title ?? "") !== ""
    readonly property bool _handArt: root.handoff && root._music && root.handoffRoles.indexOf("art") >= 0
    readonly property bool _handTitle: root.handoff && root._music && root.handoffRoles.indexOf("title") >= 0
    readonly property bool _handArtist: root.handoff && root._music && root.handoffRoles.indexOf("artist") >= 0
    readonly property var handoffTargets: ({
        restyle: true,
        clock: null,
        date: root.handoffDate && root.cfg.showDate !== false ? dateText : null,
        roles: ["title", "artist"],
        artShape: "cookie12",
        art: root._handArt ? tuneArt : null,
        title: root._handTitle ? tuneTitle : null,
        artist: root._handArtist ? tuneArtist : null
    })

    property var _held: null
    property string _heldWall: ""
    readonly property var plan: root.greeter ? null : root.preview ? ServiceLockWords.scene : root._held
    readonly property string wallSource: root.preview ? WallpaperTheme.wallpaperScreen : root._heldWall

    readonly property bool _light: root.plan?.light ?? true
    readonly property bool _bare: root.wallSource === ""
    readonly property int _wallFill: {
        const fill = Settings.wallpaperFillOrDefault(SettingsConfig.general.wallpaperFill)
        return root.preview || fill === "fill" ? Image.Stretch : fill === "full" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
    }
    readonly property color ink: root.inkFor(root._light)

    function inkFor(light) {
        return root._bare ? Colors.surfaceText : light ? Colors.primaryFixed : Colors.primaryFixedText
    }

    function ramp(a, b, v) {
        const t = Math.max(0, Math.min(1, (v - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    function lerp(a, b, t) {
        return a + (b - a) * t
    }

    readonly property var _sink: [0.5, 0.0, 0.85, 0.5]
    readonly property var _io: [0.5, 0.0, 0.15, 1.0]
    readonly property bool _fromDesk: !root.preview && !root.clockFirst && deskProbe.status === Image.Ready
    readonly property bool _home: tl.leaving && !root.dozing
    readonly property real cam: root._fromDesk
        ? tl.seg(200, 1150, root._io) * (root._home ? 1 - tl.out(40, 520, root._io) : 1)
        : 1
    readonly property real wallIn: !tl.leaving ? tl.seg(root._fromDesk ? 60 : 0, root._fromDesk ? 260 : 420, tl.standard)
        : root.dozing ? 1 - tl.out(180, 320, tl.standard) : 1 - tl.out(540, 110, tl.standard)
    readonly property real sideIn: tl.span(760, 520, tl.standard, 0, 180, tl.standard)
    property real keepIn: 0
    readonly property real keep: root.preview ? (nearImage.status === Image.Ready ? 1 : 0)
        : root.keepIn * (tl.leaving ? 1 - (root.dozing ? tl.out(300, 200, tl.standard) : tl.out(500, 130, tl.standard)) : 1)

    readonly property bool wordsUp: root.preview || (tl.t >= 430 && !tl.leaving)
    property real wake: root.fieldOpen && !root.exiting ? 1 : 0
    Behavior on wake { NumberAnimation { duration: root.exiting ? 200 : 460; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] } }

    function wakeField() {
        gateIdle.restart()
        if (root.fieldOpen || root.exiting)
            return
        root.fieldOpen = true
        Qt.callLater(() => { if (auth.input) auth.input.forceActiveFocus() })
    }

    function foldField() {
        if (!root.fieldOpen || root._busy || root._typed)
            return
        root.fieldOpen = false
    }

    Timer {
        id: gateIdle
        interval: 20000
        onTriggered: root.foldField()
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.fieldGate && root.fieldOpen
        onActivated: root.foldField()
    }

    Connections {
        target: root.context
        ignoreUnknownSignals: true
        function onCurrentTextChanged() {
            if ((root.context?.currentText ?? "") !== "")
                root.wakeField()
            else
                gateIdle.restart()
        }
    }

    LockTimeline {
        id: tl
        animated: !root.preview
        exiting: root.exiting
        inMs: 1500
        outMs: 920
    }

    property int _frames: 0
    readonly property bool _linked: root._frames >= 3

    Connections {
        target: root.Window.window
        enabled: !root._linked
        function onFrameSwapped() {
            root._frames += 1
            if (!root._linked)
                root.update()
        }
    }

    Component.onCompleted: {
        root._held = ServiceLockWords.scene
        root._heldWall = WallpaperTheme.wallpaperScreen || WallpaperTheme.wallpaper
        if (root.preview)
            ServiceLockWords.viewers += 1
    }
    Component.onDestruction: if (root.preview) ServiceLockWords.viewers -= 1

    ClockParts { id: clock }
    LockStatusModel { id: status }

    readonly property var _wall: root.sources?.wall ?? null
    readonly property real _iw: Math.max(1, wall.implicitWidth)
    readonly property real _ih: Math.max(1, wall.implicitHeight)
    readonly property rect _from: {
        const bx = root._wall ? root._wall.x : 0
        const bw = root._wall ? root._wall.width : root.width
        const mode = root._wall ? root._wall.fillMode : Image.PreserveAspectCrop
        if (mode === Image.Stretch)
            return Qt.rect(bx, 0, bw, root.height)
        const k = mode === Image.PreserveAspectFit ? Math.min(bw / root._iw, root.height / root._ih) : Math.max(bw / root._iw, root.height / root._ih)
        return Qt.rect(bx + (bw - root._iw * k) / 2, (root.height - root._ih * k) / 2, root._iw * k, root._ih * k)
    }
    readonly property var _crop: root.plan?.crop ?? null
    readonly property rect frame: {
        if (!root._crop)
            return Qt.rect(0, 0, root.width, root.height)
        const w = root._crop[2] * root._iw
        const h = root._crop[3] * root._ih
        const k = Math.max(root.width / w, root.height / h)
        return Qt.rect((root.width - w * k) / 2, (root.height - h * k) / 2, w * k, h * k)
    }
    readonly property rect _to: {
        if (!root._crop) {
            const k = Math.max(root.width / root._iw, root.height / root._ih)
            return Qt.rect((root.width - root._iw * k) / 2, (root.height - root._ih * k) / 2, root._iw * k, root._ih * k)
        }
        const w = root.frame.width / root._crop[2]
        const h = root.frame.height / root._crop[3]
        return Qt.rect(root.frame.x - root._crop[0] * w, root.frame.y - root._crop[1] * h, w, h)
    }
    readonly property rect at: Qt.rect(root.lerp(root._from.x, root._to.x, root.cam), root.lerp(root._from.y, root._to.y, root.cam),
        root.lerp(root._from.width, root._to.width, root.cam), root.lerp(root._from.height, root._to.height, root.cam))
    readonly property rect seen: root._crop
        ? Qt.rect(root.at.x + root._crop[0] * root.at.width, root.at.y + root._crop[1] * root.at.height,
            root._crop[2] * root.at.width, root._crop[3] * root.at.height)
        : Qt.rect(0, 0, root.width, root.height)
    readonly property real _top: root.plan?.top ?? 0
    readonly property real lineFrom: Math.max(90 * root.u, root.frame.x + (root.plan?.span?.[0] ?? 0) * root.frame.width)
    readonly property real lineTo: Math.min(root.width - 90 * root.u, root.frame.x + (root.plan?.span?.[1] ?? 1) * root.frame.width)
    readonly property real base: root.frame.y + (root.plan?.base ?? 0.53) * root.frame.height

    readonly property var _rects: root._fromDesk ? (root.sources?.rects ?? []).slice(0, 8) : []
    readonly property bool _apart: {
        const r = root._rects
        for (let i = 0; i < r.length; i++)
            for (let j = i + 1; j < r.length; j++)
                if (r[i].x < r[j].x + r[j].w && r[j].x < r[i].x + r[i].w && r[i].y < r[j].y + r[j].h && r[j].y < r[i].y + r[i].h)
                    return false
        return true
    }

    Image {
        id: deskProbe
        visible: false
        source: root.preview || root.clockFirst ? "" : root.desk
        asynchronous: false
        cache: true
    }

    Repeater {
        model: root._rects

        delegate: Item {
            id: patch
            required property var modelData
            x: patch.modelData.x
            y: patch.modelData.y
            width: patch.modelData.w
            height: patch.modelData.h
            clip: true
            visible: root.wallIn < 1

            Image {
                x: root._from.x - patch.x
                y: root._from.y - patch.y
                width: root._from.width
                height: root._from.height
                fillMode: root._wallFill
                source: root.wallSource
                asynchronous: false
                cache: true
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.wallIn
        visible: opacity > 0

        Rectangle {
            anchors.fill: parent
            visible: root._bare || wall.status !== Image.Ready
            color: Colors.surface
        }

        Image {
            id: wall
            x: root.at.x
            y: root.at.y
            width: root.at.width
            height: root.at.height
            visible: sharp.opacity < 1
            source: root.wallSource
            sourceSize: root.preview ? Qt.size(960, -1) : undefined
            fillMode: root._wallFill
            asynchronous: root.preview
            cache: true
        }

        Image {
            id: sharp
            x: root.seen.x
            y: root.seen.y
            width: root.seen.width
            height: root.seen.height
            visible: opacity > 0
            opacity: sharp.status === Image.Ready ? root.ramp(0.93, 1, root.cam) : 0
            source: root.plan?.image ?? ""
            sourceSize: root.preview ? Qt.size(960, -1) : undefined
            fillMode: Image.Stretch
            asynchronous: true
            cache: true
        }

        Rectangle {
            anchors.fill: parent
            visible: root.plan === null && !root._bare
            opacity: root.cam
            gradient: Gradient {
                GradientStop { position: 0.00; color: Qt.alpha(Colors.scrim, 0.42) }
                GradientStop { position: 0.16; color: Qt.alpha(Colors.scrim, 0.24) }
                GradientStop { position: 0.52; color: Qt.alpha(Colors.scrim, 0.30) }
                GradientStop { position: 0.72; color: Qt.alpha(Colors.scrim, 0.16) }
                GradientStop { position: 1.00; color: Qt.alpha(Colors.scrim, 0.55) }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.fieldGate && !root.exiting
        onClicked: root.wakeField()
    }

    Image {
        id: nearImage
        readonly property bool wanted: root.plan !== null && (root.plan.cut ?? "") !== ""
        visible: false
        source: nearImage.wanted ? root.plan.cut : ""
        sourceSize: root.preview ? Qt.size(960, -1) : undefined
        asynchronous: true
        cache: true
        mipmap: root.preview
    }

    Image {
        id: mapImage
        visible: false
        source: root._fromDesk && nearImage.wanted ? (root.plan.map ?? "") : ""
        asynchronous: true
        cache: true
    }

    readonly property bool _cutting: root._linked && nearImage.status === Image.Ready
    on_CuttingChanged: if (root._cutting && !root.preview) keepAnim.restart()

    NumberAnimation {
        id: keepAnim
        target: root
        property: "keepIn"
        from: 0
        to: 1
        duration: 220
        easing.type: Easing.InOutQuad
    }

    Item {
        id: back
        width: root.width
        height: root.height
        visible: !root._cutting
        layer.enabled: root.preview || nearImage.wanted
        layer.smooth: true
        layer.mipmap: root.preview
        layer.textureSize: root.preview ? Qt.size(960, 540) : Qt.size(0, 0)

        Repeater {
            model: root._rects

            delegate: ClippingRectangle {
                id: win
                required property int index
                required property var modelData
                readonly property int late: root._apart ? 45 * win.index : 0
                readonly property real low: root._home
                    ? 1 - tl.out(310 + win.late, 480, tl.decel)
                    : tl.seg(40 + win.late, 560, root._sink)
                opacity: win.low < 1 ? 1 : 0
                x: win.modelData.x
                y: Math.round(win.modelData.y + win.low * (root.height + 60 * root.u - win.modelData.y))
                width: win.modelData.w
                height: win.modelData.h
                radius: 18
                color: "transparent"

                Image {
                    x: -win.modelData.x
                    y: -win.modelData.y
                    width: root.width
                    height: root.height
                    source: root.desk
                    asynchronous: false
                    cache: true
                }
            }
        }

        Repeater {
            id: rows
            model: 2

            delegate: LockWordRow {
                id: row
                required property int index
                width: root.width
                height: root.height
                animated: !root.preview
                quick: root.exiting
                on: root.wordsUp && root._slot === row.index
                hour: root._said[row.index][0]
                minute: root._said[row.index][1]
                ink: root.ink
                from: root.lineFrom
                to: root.lineTo
                gapAt: root.frame.x + (root.plan?.gap ?? 0.5) * root.frame.width
                base: root.base
                cap: Math.min(500 * root.u, (root.base - 140 * root.u) / 0.75)
                drop: root.height - root.base + 420 * root.u
                lead: root._turning ? 190 : 0
            }
        }
    }

    readonly property var _ones: ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
    readonly property var _tens: ["", "", "twenty", "thirty", "forty", "fifty"]
    readonly property string hourWord: root._ones[(clock.hour24 || 0) % 12]
    readonly property string minuteWord: {
        const m = parseInt(clock.minute) || 0
        if (m === 0)
            return "o’clock"
        if (m < 10)
            return "oh " + root._ones[m]
        if (m < 20)
            return root._ones[m]
        return root._tens[Math.floor(m / 10)] + (m % 10 ? " " + root._ones[m % 10] : "")
    }
    readonly property string phrase: root.hourWord + "|" + root.minuteWord
    property var _said: [root.phrase.split("|"), ["", ""]]
    property int _slot: 0
    property bool _turning: false

    onPhraseChanged: {
        const now = root.phrase.split("|")
        const at = root._slot
        if (!root.wordsUp || root.preview) {
            root._said = at === 0 ? [now, root._said[1]] : [root._said[0], now]
            return
        }
        root._said = at === 0 ? [root._said[0], now] : [now, root._said[1]]
        root._turning = true
        root._slot = 1 - at
        turned.restart()
    }

    Timer {
        id: turned
        interval: 1400
        onTriggered: root._turning = false
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root._cutting
        property var back: root._linked ? back : null
        property var near: nearImage
        property var map: mapImage
        property vector4d whole: Qt.vector4d(root.at.x / root.width, root.at.y / root.height, root.at.width / root.width, root.at.height / root.height)
        property real cut: root.plan?.depth ?? 2
        property real mapped: mapImage.status === Image.Ready ? 1 : 0
        property vector4d area: Qt.vector4d(root.seen.x / root.width, (root.seen.y + root._top * root.seen.height) / root.height,
            root.seen.width / root.width, (1 - root._top) * root.seen.height / root.height)
        property real keep: root.keep
        property real feather: 0.06 * (1 - root.cam)
        fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/behind.frag.qsb"))
    }

    CustomText {
        id: dateText
        visible: root.cfg.showDate !== false
        x: root.edge
        y: 92 * root.u - baselineOffset
        opacity: root.handoffDate ? root.handoffReveal : root.sideIn
        content: clock.weekday + " " + clock.day + " " + clock.month
        size: Math.round(34 * root.u)
        weight: 500
        color: root.inkFor(root.plan?.inks?.tl ?? true)
        renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
    }

    Row {
        visible: root.cfg.showStatus !== false && !root.greeter
        x: root.width - width - root.edge
        y: 80 * root.u - height / 2
        spacing: 28 * root.u
        opacity: root.sideIn

        Repeater {
            model: status.entries

            delegate: Row {
                id: entry
                required property var modelData
                readonly property color tone: root.inkFor(root.plan?.inks?.tr ?? true)
                spacing: 10 * root.u

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: entry.modelData.icon
                    iconSize: Math.round(34 * root.u)
                    fill: 1
                    color: entry.tone
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.modelData.name !== "Network"
                    content: entry.modelData.value
                    size: Math.round(32 * root.u)
                    weight: 500
                    color: entry.tone
                    renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
                }
            }
        }
    }

    Row {
        id: tune
        readonly property color tone: root.inkFor(root.plan?.inks?.bl ?? true)
        visible: root._music
        x: 92 * root.u
        y: root.height - 149 * root.u
        height: 68 * root.u
        spacing: 18 * root.u

        LockShapeImage {
            id: tuneArt
            width: 68 * root.u
            height: 68 * root.u
            opacity: root._handArt ? root.handoffReveal : root.sideIn
            source: ServiceMusic.activeTrack?.artUrl ?? ""
            trackKey: (ServiceMusic.activeTrack?.title ?? "") + "|" + (ServiceMusic.activeTrack?.artist ?? "")
            shapeName: "cookie12"
            fallbackIcon: "music_note"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            CustomText {
                id: tuneTitle
                width: Math.min(implicitWidth, 420 * root.u)
                opacity: root._handTitle ? root.handoffReveal : root.sideIn
                content: ServiceMusic.activeTrack?.title ?? ""
                size: Math.round(27 * root.u)
                weight: 600
                color: tune.tone
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
            CustomText {
                id: tuneArtist
                width: Math.min(implicitWidth, 420 * root.u)
                opacity: root._handArtist ? root.handoffReveal : root.sideIn
                content: ServiceMusic.activeTrack?.artist ?? ""
                size: Math.round(22 * root.u)
                weight: 400
                color: tune.tone
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
        }

        M3IconButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 52 * root.u
            implicitHeight: 52 * root.u
            opacity: root.sideIn
            icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
            iconSize: Math.round(28 * root.u)
            iconFill: 1
            iconColor: tune.tone
            color: Qt.alpha(tune.tone, 0.16)
            onClicked: ServiceMusic.togglePlaying()
        }
    }

    Rectangle {
        visible: root.greeter
        x: 64 * root.u
        y: root.height - height - 64 * root.u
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

    Loader {
        id: nextUp
        active: Features.events && !root.greeter && root.cfg.showStatus !== false
        visible: active
        x: root.width - width - root.edge
        y: root.height - 142 * root.u
        opacity: root.sideIn * (1 - root.ramp(0, 0.4, root.wake))

        sourceComponent: Column {
            id: soon
            readonly property color tone: root.inkFor(root.plan?.inks?.br ?? true)
            readonly property var event: {
                const now = ServiceEvents.now.getTime()
                const end = new Date(ServiceEvents.now.getFullYear(), ServiceEvents.now.getMonth(), ServiceEvents.now.getDate() + 2).getTime()
                return ServiceEvents.upcoming(6, false).find(e => ServiceEvents.startMs(e) < end && (e.allDay || ServiceEvents.startMs(e) > now)) ?? null
            }
            readonly property string when: {
                if (!soon.event)
                    return ""
                const d = new Date(ServiceEvents.startMs(soon.event))
                const tomorrow = d.getDate() !== ServiceEvents.now.getDate() && d.getTime() > ServiceEvents.now.getTime()
                if (soon.event.allDay)
                    return tomorrow ? "Tomorrow" : "Today"
                return Qt.formatTime(d, clock.use24 ? "HH:mm" : "h:mm AP") + (tomorrow ? " tomorrow" : "")
            }
            visible: soon.event !== null
            Component.onCompleted: ServiceEvents.retain()
            Component.onDestruction: ServiceEvents.release()

            CustomText {
                anchors.right: parent.right
                width: Math.min(implicitWidth, 420 * root.u)
                content: soon.event ? soon.event.title : ""
                size: Math.round(27 * root.u)
                weight: 600
                color: soon.tone
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
            CustomText {
                anchors.right: parent.right
                content: soon.when
                size: Math.round(22 * root.u)
                weight: 400
                color: soon.tone
                renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            }
        }
    }

    LockPowerActions {
        visible: root.cfg.showPower !== false && !root.preview && opacity > 0
        x: root.width - width - 64 * root.u
        y: root.height - height - 64 * root.u
        opacity: root.sideIn * (root.greeter ? 1 : root.ramp(0.4, 1, root.wake))
        variant: "icons"
        box: 72 * root.u
        iconPx: Math.round(28 * root.u)
        spacing: 10 * root.u
    }

    LockAuthField {
        id: auth
        x: (root.width - width) / 2
        y: root.height - height - 64 * root.u + (1 - root.wake) * 60 * root.u
        width: 480 * root.u
        opacity: root.ramp(0.3, 0.8, root.wake)
        visible: !root.preview
        enabled: !root.exiting
        context: root.context
        fieldWidth: 480 * root.u
        fieldHeight: 72 * root.u
        fieldColor: Colors.surfaceContainerHigh
        placeholder: !root._failed ? "Password"
            : (root.context?.failedAttempts ?? 0) > 1 ? "Wrong password, attempt " + root.context.failedAttempts
            : "Wrong password"
        placeholderColor: root._failed ? Colors.error : Colors.surfaceVariantText
        placeholderFamily: Appearance.fontFamily
        placeholderSize: Math.round(24 * root.u)
        showLockIcon: false
        submitAlways: true
        showFailureLine: false
    }

    MouseArea {
        anchors.fill: auth
        enabled: root.fieldGate && !root.fieldOpen && !root.exiting
        onClicked: root.wakeField()
    }
}
