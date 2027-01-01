import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import "WallJump.js" as WallJump

Scope {
    id: root


    readonly property string source: WallpaperTheme.wallpaperScreen !== "" ? WallpaperTheme.wallpaperScreen : ""
    readonly property var effects: ({
        ink: { mode: 0, duration: 1600 },
        ember: { mode: 1, duration: 1900 },
        shatter: { mode: 2, duration: 1700 },
        hex: { mode: 3, duration: 1600 },
        shockwave: { mode: 4, duration: 1300 },
        vortex: { mode: 5, duration: 1500 },
        light: { mode: 6, duration: 1800 },
        melt: { mode: 7, duration: 1700 },
        blinds: { mode: 8, duration: 1500 },
        glitch: { mode: 9, duration: 900 },
        mosaic: { mode: 10, duration: 1400 },
        hop: { jump: true, duration: WallJump.durations.hop },
        slingshot: { jump: true, duration: WallJump.durations.slingshot }
    })
    readonly property bool videoFrame: ServiceVideoWall.wanted || ServiceVideoWall.handing
    readonly property string fill: root.videoFrame ? "crop" : Settings.wallpaperFillOrDefault(SettingsConfig.general.wallpaperFill)
    readonly property int fillMode: root.fill === "full" ? Image.PreserveAspectFit
        : root.fill === "fill" ? Image.Stretch : Image.PreserveAspectCrop
    readonly property bool glideOn: (SettingsConfig.general.wallpaperGlide ?? true) && root.fill !== "full"
        && !ServiceGameMode.active
    readonly property real overscan: root.glideOn ? 0.25 : 0
    readonly property int glideSpan: {
        let top = 1
        for (const w of Hyprland.workspaces.values)
            if (w.id > top) top = w.id
        return Math.max(5, Math.min(10, top))
    }

    readonly property bool cameraOn: WallpaperTheme.cameraOn && !ServiceGameMode.active

    function trackSettings() {
        if (!GlobalStates.settingsOpen || !root.cameraOn) {
            GlobalStates.setCamFocus("settings", null)
            return
        }
        let hit = null
        for (const t of Hyprland.toplevels.values) {
            const o = t?.lastIpcObject
            if (!o || o.title !== "Settings" || !o.at || !o.size)
                continue
            const cls = String(o.class || o.initialClass || "").toLowerCase()
            if (cls.indexOf("quickshell") < 0 && cls.indexOf("nebula") < 0)
                continue
            hit = { o: o, mon: t.monitor?.name ?? "" }
        }
        if (hit) {
            const s = Quickshell.screens.find(x => x.name === hit.mon)
            if (s) {
                GlobalStates.setCamFocus("settings", { screen: s.name, x: hit.o.at[0] - s.x, y: hit.o.at[1] - s.y,
                                                       w: hit.o.size[0], h: hit.o.size[1] })
                return
            }
        }
        const mon = Hyprland.focusedMonitor
        const f = Quickshell.screens.find(x => mon && x.name === mon.name) ?? Quickshell.screens[0]
        if (f)
            GlobalStates.setCamFocus("settings", { screen: f.name, x: (f.width - 1000) / 2, y: (f.height - 700) / 2,
                                                   w: 1000, h: 700 })
    }

    Connections {
        target: GlobalStates
        function onSettingsOpenChanged() {
            if (GlobalStates.settingsOpen)
                Hyprland.refreshToplevels()
            root.trackSettings()
            settingsSettle.restart()
        }
    }

    Connections {
        target: Hyprland
        enabled: GlobalStates.settingsOpen && root.cameraOn
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "fullscreen"]
                    .indexOf(event.name) >= 0) {
                Hyprland.refreshToplevels()
                settingsSettle.restart()
            }
        }
    }

    Timer {
        id: settingsSettle
        interval: 160
        onTriggered: root.trackSettings()
    }

    Timer {
        interval: 900
        repeat: true
        running: GlobalStates.settingsOpen && root.cameraOn
        onTriggered: {
            Hyprland.refreshToplevels()
            settingsSettle.restart()
        }
    }

    readonly property string transition: {
        const t = SettingsConfig.theme.transitionType ?? ""
        return t === "none" || t === "random" || root.effects[t] ? t : "ink"
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            anchors { top: true; left: true; right: true; bottom: true }
            color: "black"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "quickshell:wallpaper"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property var camRect: {
                const m = GlobalStates.camFocus, name = win.modelData.name
                let a = 0, sx = 0, sy = 0
                for (const k in m) {
                    const r = m[k]
                    if (!r || r.screen !== name || r.w <= 0 || r.h <= 0)
                        continue
                    const ar = r.w * r.h
                    a += ar
                    sx += (r.x + r.w / 2) * ar
                    sy += (r.y + r.h / 2) * ar
                }
                return a > 0 ? { cx: sx / a, cy: sy / a, area: a } : null
            }
            readonly property bool frontIsSnap: ServiceVideoWall.snapshot !== ""
                && win.frontImg.source.toString() === ServiceVideoWall.snapshot
            readonly property bool camOn: root.cameraOn && win.camRect !== null && !root.videoFrame && !win.frontIsSnap
                && !ServiceFarewell.busy && ServiceArrival.idle
            property real cam: win.camOn ? 1 : 0
            Behavior on cam {
                NumberAnimation {
                    duration: win.camOn ? 850 : ServiceFarewell.busy ? 380 : 620
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                }
            }
            property real camFx: 0.5
            property real camFy: 0.5
            property real camSx: 1
            property real camSy: 0
            property real camS: 1
            Behavior on camFx { enabled: win.cam > 0.02; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Behavior on camFy { enabled: win.cam > 0.02; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Behavior on camSx { enabled: win.cam > 0.02; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Behavior on camSy { enabled: win.cam > 0.02; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Behavior on camS { enabled: win.cam > 0.02; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            onCamRectChanged: win.aimCamera()
            function aimCamera() {
                const r = win.camRect, W = win.width, H = win.height
                if (!r || W <= 0 || H <= 0)
                    return
                const cx = Math.max(0, Math.min(1, r.cx / W)), cy = Math.max(0, Math.min(1, r.cy / H))
                let dx = (cx - 0.5) * 2, dy = (cy - 0.5) * 2
                const len = Math.hypot(dx, dy)
                if (len > 1) {
                    dx /= len
                    dy /= len
                } else if (len < 0.35) {
                    const k = len > 0.02 ? 0.35 / len : 0
                    dx = len > 0.02 ? dx * k : 0.35
                    dy = len > 0.02 ? dy * k : 0
                }
                win.camFx = Math.max(0.2, Math.min(0.8, cx))
                win.camFy = Math.max(0.2, Math.min(0.8, cy))
                win.camSx = dx
                win.camSy = dy
                win.camS = Math.max(0.45, Math.min(1, Math.sqrt(r.area / (W * H * 0.4))))
            }
            readonly property real camShift: 0.04 * win.camS * win.cam
            readonly property real camZoom: {
                const base = 1 + 0.065 * win.camS * win.cam
                const sxu = Math.abs(win.camSx) * win.camShift * win.height / Math.max(1, win.width)
                const syu = Math.abs(win.camSy) * win.camShift
                const fx = Math.max(0.05, Math.min(win.camFx, 1 - win.camFx))
                const fy = Math.max(0.05, Math.min(win.camFy, 1 - win.camFy))
                const need = Math.max(0.6 * sxu / fx, 0.6 * syu / fy)
                return Math.max(base, 1 / Math.max(0.5, 1 - need))
            }
            property string depthPath: ""
            property string depthFor: ""
            readonly property bool depthMatch: depthImg.status === Image.Ready && win.depthFor !== ""
                && win.frontImg.source.toString() === win.depthFor
            readonly property bool depthOk: win.depthMatch && !swap.running
            property real depthMix: 0
            onDepthOkChanged: {
                depthAnim.stop()
                depthAnim.to = win.depthOk ? 1 : 0
                depthAnim.duration = win.depthOk ? 900 : 350
                depthAnim.start()
            }

            NumberAnimation {
                id: depthAnim
                target: win
                property: "depthMix"
                easing.type: Easing.InOutCubic
            }

            function syncDepth() {
                const p = WallpaperTheme.wallpaperDepth, f = WallpaperTheme.wallpaperDepthFor
                if (p === "" || win.moving || (p === win.depthPath && f === win.depthFor))
                    return
                depthAnim.stop()
                win.depthMix = 0
                win.depthPath = p
                win.depthFor = f
            }

            Connections {
                target: WallpaperTheme
                function onWallpaperDepthChanged() {
                    win.syncDepth()
                }
            }

            property bool aFront: true
            readonly property Image frontImg: win.aFront ? imgA : imgB
            readonly property Image backImg: win.aFront ? imgB : imgA
            readonly property string wanted: root.source
            property real progress: 0
            property real swapMode: 0
            property vector2d swapOrigin: Qt.vector2d(width / 2, height / 2)
            property real swapSeed: 0

            property bool jumping: false
            readonly property bool moving: swap.running || win.jumping
            property bool counted: false
            onMovingChanged: {
                win.countMove(win.moving)
                if (!win.moving)
                    Qt.callLater(win.syncDepth)
            }
            Component.onDestruction: {
                win.countMove(false)
                GlobalStates.setWallWindow(win.modelData.name, null)
            }
            function countMove(on) {
                if (on === win.counted)
                    return
                win.counted = on
                GlobalStates.wallpaperMoves = Math.max(0, GlobalStates.wallpaperMoves + (on ? 1 : -1))
            }
            property string jumpKind: "slingshot"
            property var jumpGeom: null
            property real jumpT: 0
            readonly property var jf: win.jumping && win.jumpGeom ? WallJump.frame(win.jumpKind, win.jumpT, win.jumpGeom) : null
            readonly property vector4d jumpView: {
                const to = win.viewFor(win.backImg)
                const f = win.jf, img = win.backImg
                if (!f || f.w <= 0 || f.h <= 0 || img.implicitWidth <= 0 || img.implicitHeight <= 0)
                    return to
                const s = Math.max(f.w / img.implicitWidth, f.h / img.implicitHeight)
                const vw = f.w / (img.implicitWidth * s), vh = f.h / (img.implicitHeight * s)
                const e = f.e
                return Qt.vector4d((0.5 - vw / 2) * (1 - e) + to.x * e, (0.5 - vh / 2) * (1 - e) + to.y * e,
                                   vw * (1 - e) + to.z * e, vh * (1 - e) + to.w * e)
            }

            readonly property var hmon: Hyprland.monitorFor(win.modelData)
            readonly property int liveWs: win.hmon?.activeWorkspace?.id ?? 1
            property int glideWs: 1
            onLiveWsChanged: if (win.liveWs > 0) win.glideWs = win.liveWs
            Component.onCompleted: {
                if (win.liveWs > 0) win.glideWs = win.liveWs
                win.syncDepth()
                win.load()
                GlobalStates.setWallWindow(win.modelData.name, win)
            }

            property real glide: (Math.min(win.glideWs, root.glideSpan) - 1) / (root.glideSpan - 1)
            Behavior on glide {
                NumberAnimation {
                    duration: 700
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
                }
            }
            readonly property real imgWidth: win.width * (1 + root.overscan)
            readonly property real imgX: -win.glide * win.width * root.overscan

            function viewFor(img) {
                return win.viewAt(img, img.x)
            }

            function viewAt(img, left) {
                const nw = img.implicitWidth, nh = img.implicitHeight
                if (nw <= 0 || nh <= 0 || img.width <= 0 || img.height <= 0)
                    return Qt.vector4d(0, 0, 1, 1)
                let sx = img.width / nw, sy = img.height / nh
                if (img.fillMode !== Image.Stretch) {
                    const s = img.fillMode === Image.PreserveAspectFit ? Math.min(sx, sy) : Math.max(sx, sy)
                    sx = s
                    sy = s
                }
                const pw = nw * sx, ph = nh * sy
                const px = left + (img.width - pw) / 2, py = (img.height - ph) / 2
                return Qt.vector4d(-px / pw, -py / ph, win.width / pw, win.height / ph)
            }

            onWantedChanged: win.load()

            readonly property vector4d frontView: win.viewFor(win.frontImg)
            readonly property real restX: -(Math.min(win.glideWs, root.glideSpan) - 1) / (root.glideSpan - 1) * win.width * root.overscan
            readonly property vector4d restView: win.viewAt(win.frontImg, win.restX)
            readonly property string frontSource: win.frontImg.source.toString()
            readonly property bool reportView: ServiceVideoWall.sourceIsVideo && !ServiceVideoWall.handing
                && win.frontImg.status === Image.Ready && !swap.running && !win.jumping
            onFrontViewChanged: win.sendView()
            onReportViewChanged: win.sendView()

            function sendView() {
                if (!win.reportView)
                    return
                const v = win.frontView
                ServiceVideoWall.setView(win.modelData.name, v.x, v.y, v.z, v.w)
            }

            Connections {
                target: ServiceVideoWall
                function onSnapshotChanged() {
                    win.showSnapshot()
                }
                function onHandingChanged() {
                    if (!ServiceVideoWall.handing)
                        win.load()
                }
            }

            function showSnapshot() {
                const s = ServiceVideoWall.snapshot
                if (s === "" || !ServiceVideoWall.handing)
                    return
                if (swap.running || win.jumping) {
                    swap.stop()
                    win.endJump()
                    win.finish()
                }
                win.backImg.source = s
                if (win.backImg.status === Image.Ready)
                    win.ready(win.backImg)
            }

            function load() {
                if (win.wanted === "" || ServiceVideoWall.handing)
                    return
                if (swap.running || win.jumping) {
                    swap.stop()
                    win.endJump()
                    win.finish()
                }
                if (win.frontImg.source.toString() === win.wanted) {
                    win.backImg.source = ""
                    return
                }
                if (win.frontImg.status !== Image.Ready) {
                    win.frontImg.source = win.wanted
                    return
                }
                win.backImg.source = win.wanted
                if (win.backImg.status === Image.Ready)
                    win.begin()
            }

            function ready(img) {
                if (img === win.backImg && ServiceVideoWall.handing && ServiceVideoWall.snapshot !== ""
                        && img.source.toString() === ServiceVideoWall.snapshot) {
                    win.aFront = !win.aFront
                    win.backImg.source = ""
                    ServiceVideoWall.snapShown(win.modelData.name)
                    return
                }
                if (img === win.backImg && img.source.toString() === win.wanted && !swap.running && !win.jumping)
                    win.begin()
            }

            function begin() {
                let t = root.transition
                if (t === "none" || ServiceReveal.busy) {
                    win.finish()
                    return
                }
                if (t === "random") {
                    const names = Object.keys(root.effects)
                    t = names[Math.floor(Math.random() * names.length)]
                }
                const fx = root.effects[t]
                if (fx.jump) {
                    win.beginJump(t, fx.duration)
                    return
                }
                win.swapMode = fx.mode
                win.swapOrigin = Qt.vector2d(win.width * (0.2 + Math.random() * 0.6), win.height * (0.2 + Math.random() * 0.6))
                win.swapSeed = Math.random() * 10
                swap.duration = fx.duration
                win.progress = 0
                swap.warm = false
                swap.start()
            }

            function beginJump(kind, duration) {
                const W = win.width, H = win.height
                const o = GlobalStates.wallJumpOrigin
                const ok = !!o && o.screen === win.modelData.name && Math.abs(o.winW - W) < 2
                    && Math.abs(o.winH - H) < 2 && Date.now() - o.at < 20000
                let b0 = 0, b1 = H, perch = false
                let src = Qt.rect(W / 2 - H * 0.083, H + 12, H * 0.166, H * 0.104)
                if (ok) {
                    GlobalStates.wallJumpOrigin = null
                    src = Qt.rect(o.x, o.y, o.w, o.h)
                    if (o.top >= H - o.bottom) {
                        b1 = Math.max(o.top, H * 0.1)
                        perch = o.top > H * 0.2
                    } else {
                        b0 = Math.min(o.bottom, H * 0.9)
                    }
                }
                win.jumpKind = kind === "hop" && perch ? "hop" : "slingshot"
                jump.duration = WallJump.durations[win.jumpKind] ?? duration
                win.jumpGeom = { src: src, w: W, h: H, b0: b0, b1: b1 }
                win.jumpT = 0
                win.jumping = true
                launchTimer.restart()
                if (win.flyerWarm && win.flyReady)
                    Qt.callLater(win.launch)
            }

            function launch() {
                if (!win.jumping || jump.running)
                    return
                launchTimer.stop()
                jump.warm = false
                jump.start()
            }

            function endJump() {
                jump.stop()
                launchTimer.stop()
                win.jumping = false
                win.jumpT = 0
                ServiceVideoWall.wallpaperSettled()
            }

            function finish() {
                win.aFront = !win.aFront
                win.progress = 0
                win.backImg.source = ""
                ServiceVideoWall.wallpaperSettled()
            }

            FrameAnimation {
                id: swap
                property int duration: 1000
                property bool warm: false
                onTriggered: {
                    if (!swap.warm) {
                        swap.warm = true
                        return
                    }
                    win.progress = Math.min(1, win.progress + Math.min(swap.frameTime, 0.034) * 1000 / swap.duration)
                    if (win.progress >= 1) {
                        swap.stop()
                        win.finish()
                    }
                }
            }

            FrameAnimation {
                id: jump
                property int duration: 1000
                property bool warm: false
                onTriggered: {
                    if (!jump.warm) {
                        jump.warm = true
                        return
                    }
                    win.jumpT = Math.min(jump.duration, win.jumpT + Math.min(jump.frameTime, 0.034) * 1000)
                    if (win.jumpT >= jump.duration) {
                        win.endJump()
                        win.finish()
                    }
                }
            }

            Timer {
                id: launchTimer
                interval: 350
                onTriggered: win.launch()
            }

            Image {
                id: depthImg
                visible: false
                source: win.depthPath
                asynchronous: true
                cache: false
            }

            readonly property var arr: ServiceArrival.idle ? null : ServiceArrival.scene()
            readonly property bool arrFx: !ServiceArrival.idle && !ServiceArrival.soft
                && (ServiceArrival.chosen === "focus" || ServiceArrival.lead)

            Item {
                id: scene
                anchors.fill: parent
                visible: !arrivalFx.active
                layer.enabled: win.cam > 0.001
                layer.smooth: true
                layer.textureSize: Qt.size(Math.ceil(scene.width * WallpaperTheme.camHeadroom), Math.ceil(scene.height * WallpaperTheme.camHeadroom))
                layer.effect: ShaderEffect {
                    property vector4d view: win.viewFor(win.frontImg)
                    property vector2d aim: Qt.vector2d(win.camFx, win.camFy)
                    property vector2d shift: Qt.vector2d(win.camSx * win.camShift * win.height / Math.max(1, win.width),
                                                         win.camSy * win.camShift)
                    property real zoom: win.camZoom
                    property real depthMix: win.depthMatch ? win.depthMix : 0
                    property var depthTex: depthImg.status === Image.Ready ? depthImg : win.frontImg
                    property vector4d hole: win.jf && win.jf.under && win.width > 0 && win.height > 0
                        ? Qt.vector4d(win.jf.x / win.width, win.jf.y / win.height, win.jf.w / win.width, win.jf.h / win.height)
                        : Qt.vector4d(0, 0, 0, 0)
                    property real holeOn: win.jf && win.jf.under ? 1 : 0
                    fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/wallcam.frag.qsb"))
                }

            Image {
                id: imgA
                x: win.imgX
                width: win.imgWidth
                height: win.height
                visible: win.frontImg === imgA && !swap.running && !win.jumping
                fillMode: root.fillMode
                asynchronous: true
                onStatusChanged: if (status === Image.Ready) {
                    GlobalStates.wallpaperShown = true
                    win.ready(imgA)
                }
            }

            Image {
                id: imgB
                x: win.imgX
                width: win.imgWidth
                height: win.height
                visible: win.frontImg === imgB && !swap.running && !win.jumping
                fillMode: root.fillMode
                asynchronous: true
                onStatusChanged: if (status === Image.Ready) {
                    GlobalStates.wallpaperShown = true
                    win.ready(imgB)
                }
            }

            ShaderEffect {
                anchors.fill: parent
                visible: swap.running
                property vector2d itemSize: Qt.vector2d(width, height)
                property real progress: win.progress
                property real mode: win.swapMode
                property vector2d origin: win.swapOrigin
                property real time: win.progress * swap.duration / 1000
                property real seed: win.swapSeed
                property color accent: Colors.primary
                property vector4d fromView: win.viewFor(win.frontImg)
                property vector4d toView: win.viewFor(win.backImg)
                property var fromTex: win.frontImg
                property var toTex: win.backImg
                fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/wallswap.frag.qsb"))
            }

            ShaderEffect {
                anchors.fill: parent
                visible: win.jumping
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector4d card: win.jf && win.jf.under ? Qt.vector4d(win.jf.x, win.jf.y, win.jf.w, win.jf.h)
                                                               : Qt.vector4d(0, 0, 0, 0)
                property real radius: win.jf ? win.jf.r : 0
                property real dim: win.jf ? win.jf.dim : 0
                property real shadow: win.jf ? win.jf.sh : 0
                property vector4d fromView: win.viewFor(win.frontImg)
                property vector4d view: win.jumpView
                property var fromTex: win.frontImg
                property var toTex: win.backImg
                fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/walljump.frag.qsb"))
            }
            }

            Loader {
                id: arrivalFx
                anchors.fill: parent
                active: win.arrFx
                sourceComponent: MultiEffect {
                    source: scene
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 48
                    blur: win.arr ? win.arr.blur : 0
                    transform: Scale {
                        origin.x: win.width / 2
                        origin.y: win.height / 2
                        xScale: win.arr ? win.arr.zoom : 1
                        yScale: win.arr ? win.arr.zoom : 1
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                color: "black"
                visible: opacity > 0.001
                opacity: win.arr ? win.arr.dark : 0
            }

            property bool flyerWarm: false
            property bool flyReady: false
            onJumpingChanged: {
                if (win.jumping) {
                    flyerLinger.stop()
                    win.flyerWarm = true
                } else {
                    flyerLinger.restart()
                }
            }

            Timer {
                id: flyerLinger
                interval: 4000
                onTriggered: win.flyerWarm = false
            }

            Loader {
                active: win.jumping || win.flyerWarm
                sourceComponent: PanelWindow {
                    screen: win.modelData
                    anchors { top: true; left: true; right: true; bottom: true }
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    mask: Region {}
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "quickshell:walljump"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    Item {
                        anchors.fill: parent
                        transform: Scale {
                            origin.x: win.camFx * win.width
                            origin.y: win.camFy * win.height
                            xScale: 1 + (win.camZoom - 1) * (win.jf ? win.jf.z : 1)
                            yScale: 1 + (win.camZoom - 1) * (win.jf ? win.jf.z : 1)
                        }

                    Item {
                        id: flyer
                        readonly property var f: win.jf
                        visible: !!flyer.f && flyer.f.over
                        x: flyer.f ? flyer.f.x : 0
                        y: flyer.f ? flyer.f.y : 0
                        width: flyer.f ? flyer.f.w : 0
                        height: flyer.f ? flyer.f.h : 0
                        rotation: flyer.f ? flyer.f.rot : 0

                        Image {
                            id: flyImg
                            visible: false
                            source: win.wanted
                            sourceSize.width: Math.round(win.width * 0.3)
                            mipmap: true
                            asynchronous: true
                            onStatusChanged: {
                                win.flyReady = status === Image.Ready || status === Image.Error
                                if (win.flyReady)
                                    win.launch()
                            }
                            Component.onCompleted: {
                                win.flyReady = status === Image.Ready
                                if (win.flyReady)
                                    win.launch()
                            }
                            Component.onDestruction: win.flyReady = false
                        }

                        ShaderEffect {
                            readonly property real sh: flyer.f ? flyer.f.sh : 0
                            property real soft: 8 + 52 * sh
                            property real drop: 22 * sh
                            property real pad: Math.ceil(soft + drop + 4)
                            x: -pad
                            y: -pad
                            width: flyer.width + 2 * pad
                            height: flyer.height + 2 * pad
                            visible: flyImg.status === Image.Ready
                            property var source: flyImg
                            property vector2d itemSize: Qt.vector2d(width, height)
                            property vector2d texSize: Qt.vector2d(flyImg.implicitWidth, flyImg.implicitHeight)
                            property real radius: flyer.f ? flyer.f.r : 0
                            property real shadow: sh
                            fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/wallfly.frag.qsb"))
                        }
                    }
                    }
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                visible: KindleMode.wallpaper === "blank"
                color: Colors.surfaceContainer
            }
        }
    }
}
