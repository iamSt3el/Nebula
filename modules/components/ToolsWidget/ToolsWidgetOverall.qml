import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import Nebula
import Quickshell
import Quickshell.Hyprland

Item {
    id: root
    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight
    width: implicitWidth
    height: implicitHeight

    property real clock: 0
    property bool opening: true
    property string mode: "camera"

    readonly property bool rec: ServiceTools.isRecording
    readonly property bool cam: root.mode === "camera"
    readonly property var last: (ServiceCaptures.items ?? []).length > 0 ? ServiceCaptures.items[0] : null
    readonly property bool lastVideo: !!root.last && root.last.kind === "video"

    readonly property string audio: SettingsConfig.recording.audioEnabled
                                    ? (SettingsConfig.recording.audioSource ?? "mic") : "off"

    readonly property var actions: [
        { icon: "select",             label: root.cam ? "Capture an area"    : "Record an area",   act: "area"     },
        { icon: "window",             label: root.cam ? "Capture a window"   : "Record a window",  act: "window"   },
        { icon: "screenshot_monitor", label: root.cam ? "Capture the screen" : "Record the screen", act: "screen"  },
        { icon: "text_fields",        label: "Copy text from an area",                               act: "ocrarea"  },
        { icon: "text_select_start",  label: "Select text on screen",                                act: "livetext" },
        { icon: "colorize",           label: "Pick a colour",                                        act: "color"    }
    ]

    function c01(x) {
        return x < 0 ? 0 : x > 1 ? 1 : x
    }

    function cub(x) {
        return 1 - Math.pow(1 - x, 3)
    }

    function spr(t, kind) {
        if (t <= 0) return 0
        const sp = M3Motion.springs[kind]
        const z = sp[0]
        const w0 = Math.sqrt(sp[1])
        const s = t / 1000
        if (z >= 1) return 1 - Math.exp(-w0 * s) * (1 + w0 * s)
        const wd = w0 * Math.sqrt(1 - z * z)
        return 1 - Math.exp(-z * w0 * s) * (Math.cos(wd * s) + (z * w0 / wd) * Math.sin(wd * s))
    }

    function block(i, openDelay) {
        const t = root.clock
        if (root.opening) {
            const d = openDelay
            return { o: root.c01((t - d) / 120), ty: 14 * (1 - root.spr(t - d, "default")) }
        }
        const d = (8 - i) * 20
        return { o: 1 - root.c01((t - d) / 120), ty: 10 * root.c01((t - d) / 150) }
    }

    function bloom(i) {
        const t = root.clock
        if (root.opening) {
            const d = (i - 1) * 45
            const pop = root.spr(t - d, "fast")
            return {
                pop: pop,
                shapeO: 1 - root.c01((t - d - 260) / 80),
                morph: root.c01((t - d - 180) / 160),
                angle: (1 - pop) * -60,
                bgO: root.c01((t - d - 200) / 40),
                wf: root.spr(t - d - 200, "default"),
                lo: root.c01((t - d - 300) / 160),
                io: root.c01((t - d) / 60)
            }
        }
        const d = (8 - i) * 20
        const g = root.c01((t - d - 180) / 60)
        const shrink = root.c01((t - d - 220) / 140)
        const pop = 1 - root.cub(shrink)
        return {
            pop: pop,
            shapeO: g,
            morph: 1 - g,
            angle: -60 * shrink,
            bgO: 1 - g,
            wf: 1 - root.cub(root.c01((t - d - 40) / 160)),
            lo: 1 - root.c01((t - d) / 60),
            io: root.c01(pop * 1.5)
        }
    }

    readonly property var fabM: {
        const t = root.clock
        if (root.opening) {
            const s = root.spr(t, "fast")
            return { o: root.c01(t / 80), turn: 1 - s }
        }
        const d = 8 * 20 + 240
        return { o: 1 - root.c01((t - d) / 100), turn: root.cub(root.c01((t - d) / 150)) }
    }

    function close() {
        GlobalStates.toolsWidgetOpen = false
    }

    function trigger(act) {
        const mon = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

        var selectorMode = ""
        if (act === "window")       selectorMode = root.cam ? "window-screenshot" : "window-recording"
        else if (act === "area")    selectorMode = root.cam ? "screenshot" : "recording"
        else if (act === "ocrarea") selectorMode = "ocr"
        else if (act === "screen" && Quickshell.screens.length > 1)
            selectorMode = root.cam ? "screen-screenshot" : "screen-recording"

        root.close()

        if (selectorMode !== "") {
            GlobalStates.areaSelectMode = selectorMode
            GlobalStates.areaSelectOpen = true
        } else if (act === "screen") {
            if (root.cam) ServiceTools.takeScreenshot("Screen")
            else          ServiceTools.startDelayed("Screen", "")
        } else if (act === "livetext") {
            if (mon !== "") ServiceTools.startLiveText(mon, M3Motion.panel.closeDuration + 80)
        } else if (act === "color") {
            ServiceTools.pickColor()
        }
    }

    function handleKey(key) {
        if (root.rec) return false
        if (key === Qt.Key_Tab) {
            root.mode = root.cam ? "recording" : "camera"
            return true
        }
        const n = key - Qt.Key_1
        if (n >= 0 && n < root.actions.length) {
            root.trigger(root.actions[n].act)
            return true
        }
        return false
    }

    function cycleDelay() {
        const seq = [0, 3, 5, 10]
        ServiceTools.captureDelay = seq[(seq.indexOf(ServiceTools.captureDelay) + 1) % seq.length]
    }

    function cycleAudio() {
        const seq = ["off", "mic", "system", "both"]
        const next = seq[(seq.indexOf(root.audio) + 1) % seq.length]
        if (next === "off")
            SettingsConfig.recording = Object.assign({}, SettingsConfig.recording, { audioEnabled: false })
        else
            SettingsConfig.recording = Object.assign({}, SettingsConfig.recording, { audioEnabled: true, audioSource: next })
    }

    Component.onCompleted: ServiceCaptures.refresh()

    Connections {
        target: GlobalStates

        function onToolsWidgetOpenChanged() {
            if (GlobalStates.toolsWidgetOpen) ServiceCaptures.refresh()
        }
    }

    ColumnLayout {
        id: col
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 8

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: lastCard
            Layout.alignment: Qt.AlignRight
            Layout.bottomMargin: 4
            visible: !!root.last && !root.rec
            implicitWidth: 320
            implicitHeight: 78
            radius: 24
            color: Colors.surfaceContainerHigh
            Lift {}

            readonly property var m: root.block(8, 6 * 45 + 270)
            opacity: lastCard.m.o
            transform: Translate { y: lastCard.m.ty }

            RowLayout {
                anchors { fill: parent; margins: 10 }
                spacing: 12

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 58
                    radius: 14
                    color: Colors.surfaceContainerHighest
                    clip: true

                    Image {
                        id: lastThumb
                        anchors.fill: parent
                        source: root.last && root.last.thumb !== "" ? root.last.thumb : ""
                        sourceSize: Qt.size(184, 116)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready

                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: lastThumb.width
                                height: lastThumb.height
                                radius: 14
                            }
                        }
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: lastThumb.status !== Image.Ready
                        content: root.lastVideo ? "movie" : "image"
                        iconSize: 22
                        color: Colors.outline
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    CustomText {
                        Layout.fillWidth: true
                        content: root.lastVideo ? "Last recording" : "Last screenshot"
                        size: 13; weight: 600
                        color: Colors.surfaceText
                        elide: Text.ElideRight
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: root.last
                                 ? ServiceCaptures.humanAge(root.last.mtime)
                                   + (root.lastVideo && root.last.duration > 0 ? ", " + ServiceCaptures.clock(root.last.duration) : "")
                                   + ", " + ServiceCaptures.humanSize(root.last.size)
                                 : ""
                        size: 11; weight: 500
                        color: Colors.outline
                        elide: Text.ElideRight
                    }

                    Row {
                        Layout.topMargin: 2
                        spacing: 4

                        M3IconButton {
                            width: 30; height: 30
                            icon: root.lastVideo ? "play_arrow" : "content_copy"
                            iconSize: 16
                            tip: root.lastVideo ? "Play" : "Copy"
                            onClicked: {
                                if (root.lastVideo) Quickshell.execDetached(["xdg-open", root.last.path])
                                else                ServiceTools.copyScreenshot(root.last.path)
                                root.close()
                            }
                        }
                        M3IconButton {
                            visible: !root.lastVideo
                            width: 30; height: 30
                            icon: "edit"
                            iconSize: 16
                            tip: "Edit"
                            onClicked: {
                                ServiceTools.editScreenshot(root.last.path)
                                root.close()
                            }
                        }
                        M3IconButton {
                            visible: Features.phone
                            width: 30; height: 30
                            icon: "smartphone"
                            iconSize: 16
                            tip: "Send to phone"
                            onClicked: {
                                ServicePhone.share([root.last.path])
                                root.close()
                                GlobalStates.phoneOpen = true
                            }
                        }
                        M3IconButton {
                            width: 30; height: 30
                            icon: "delete"
                            iconSize: 16
                            iconColor: Colors.error
                            tip: "Delete"
                            onClicked: {
                                const p = root.last.path
                                ServiceTools.deleteScreenshot(p)
                                ServiceCaptures.forget(p)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: toolbar
            Layout.alignment: Qt.AlignRight
            visible: !root.rec
            implicitWidth: toolRow.implicitWidth + 8
            implicitHeight: 48
            radius: 24
            color: Colors.surfaceContainerHigh
            Lift {}

            readonly property var m: root.block(7, 6 * 45 + 240)
            opacity: toolbar.m.o
            transform: Translate { y: toolbar.m.ty }

            Behavior on implicitWidth { SpatialAnim { speed: "fast" } }

            Row {
                id: toolRow
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                ToolBtn {
                    icon: "photo_camera"
                    toggled: root.cam
                    tip: "Screenshots"
                    onClicked: root.mode = "camera"
                }
                ToolBtn {
                    icon: "videocam"
                    toggled: !root.cam
                    tip: "Recordings"
                    onClicked: root.mode = "recording"
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 9; height: 24
                    color: "transparent"
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.centerIn: parent
                        width: 1; height: 20
                        color: Colors.outlineVariant
                    }
                }

                ToolBtn {
                    visible: root.cam
                    icon: ServiceTools.captureDelay > 0 ? "timer" : "timer_off"
                    label: ServiceTools.captureDelay > 0 ? ServiceTools.captureDelay + "s" : ""
                    toggled: ServiceTools.captureDelay > 0
                    tip: ServiceTools.captureDelay > 0 ? "Wait " + ServiceTools.captureDelay + " seconds" : "No delay"
                    onClicked: root.cycleDelay()
                }
                ToolBtn {
                    visible: root.cam
                    icon: "ac_unit"
                    toggled: ServiceTools.freeze
                    tip: ServiceTools.freeze ? "Select on a frozen screen" : "Select on the live screen"
                    onClicked: ServiceTools.setFreeze(!ServiceTools.freeze)
                }
                ToolBtn {
                    visible: !root.cam
                    icon: root.audio === "mic" ? "mic"
                        : root.audio === "system" ? "volume_up"
                        : root.audio === "both" ? "graphic_eq" : "mic_off"
                    toggled: root.audio !== "off"
                    tip: root.audio === "mic" ? "Recording the mic"
                       : root.audio === "system" ? "Recording desktop sound"
                       : root.audio === "both" ? "Recording mic and desktop sound" : "Recording without sound"
                    onClicked: root.cycleAudio()
                }
                ToolBtn {
                    icon: "folder_open"
                    tip: "Open folder"
                    onClicked: {
                        Quickshell.execDetached(["xdg-open",
                            Paths.expand(SettingsConfig.screenshot.outputPath)])
                        root.close()
                    }
                }
                ToolBtn {
                    icon: "settings"
                    tip: "Settings"
                    onClicked: {
                        root.close()
                        GlobalStates.settingsPage = 7
                        GlobalStates.settingsOpen = true
                    }
                }
            }
        }

        Repeater {
            model: root.actions

            delegate: MenuItem {
                required property var modelData
                required property int index

                visible: !root.rec
                icon: modelData.icon
                label: modelData.label
                key: String(index + 1)
                primary: index === 0
                m: root.bloom(root.actions.length - index)
                onActivated: root.trigger(modelData.act)
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: consoleCard
            Layout.alignment: Qt.AlignRight
            visible: root.rec
            implicitWidth: 400
            implicitHeight: recConsole.implicitHeight + 32
            radius: 28
            color: Colors.surfaceContainerLow
            Lift {}

            readonly property var m: root.block(1, 60)
            opacity: consoleCard.m.o
            transform: Translate { y: consoleCard.m.ty }

            ToolsConsole {
                id: recConsole
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            }
        }

        Item {
            id: fab
            Layout.alignment: Qt.AlignRight
            implicitWidth: 56
            implicitHeight: 56
            opacity: root.fabM.o

            M3Spring {
                id: fabHover
                to: fabRipple.containsMouse ? 0.85 : 0
                speed: "effects"
                epsilon: 0.005
            }

            ShapePainter {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 3
                width: 56 + 4 * fabHover.value
                height: width
                fromShape: "cookie9"
                toShape: "circle"
                progress: fabHover.value
                angle: root.fabM.turn * -120
                color: Qt.alpha(Colors.shadow, 0.35)
            }

            ShapePainter {
                anchors.centerIn: parent
                width: 56 + 4 * fabHover.value
                height: width
                fromShape: "cookie9"
                toShape: "circle"
                progress: fabHover.value
                angle: root.fabM.turn * -120
                color: Colors.primary
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "close"
                iconSize: fabRipple.containsMouse ? 26 : 24
                color: Colors.primaryText
                rotation: root.fabM.turn * -90
                Behavior on iconSize { SpatialAnim { speed: "fast" } }
            }

            RippleEffect {
                id: fabRipple
                anchors.fill: parent
                radius: 28
                hoverColor: Qt.alpha(Colors.primaryText, 0.08)
                rippleColor: Qt.alpha(Colors.primaryText, 0.20)
                onClicked: root.close()
            }
        }
    }

    component Lift: Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        z: -1
        anchors.fill: parent
        anchors.topMargin: 3
        anchors.bottomMargin: -3
        radius: parent ? parent.radius : 0
        color: Qt.alpha(Colors.shadow, 0.35)
    }

    component ToolBtn: M3Button {
        id: tb
        property string tip: ""
        anchors.verticalCenter: parent.verticalCenter
        size: "small"
        variant: "text"

        HoverHandler { id: tbHover }

        CustomToolTip {
            visible: tbHover.hovered && tb.tip !== ""
            content: tb.tip
        }
    }

    component MenuItem: Item {
        id: mi

        property string icon: ""
        property string label: ""
        property string key: ""
        property bool primary: false
        property var m: ({ pop: 1, shapeO: 0, morph: 1, angle: 0, bgO: 1, wf: 1, lo: 1, io: 1 })
        signal activated()

        readonly property color ink: mi.primary ? Colors.primaryText : Colors.primaryContainerText
        readonly property color fill: mi.primary ? Colors.primary : Colors.primaryContainer

        property real full: miRow.implicitWidth + 32
        Behavior on full { SpatialAnim { speed: "fast" } }

        Layout.alignment: Qt.AlignRight
        implicitWidth: 56 + (mi.full - 56) * Math.max(0, mi.m.wf)
        implicitHeight: 56

        M3Spring {
            id: miSpring
            to: miRipple.pressed ? 16 : 28
            speed: "effects"
            epsilon: 0.01
        }

        ShapePainter {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 28 - width / 2
            width: 56 * Math.max(0, mi.m.pop)
            height: width
            visible: mi.m.shapeO > 0.01 && width > 0.5
            opacity: mi.m.shapeO
            fromShape: "cookie9"
            toShape: "circle"
            progress: mi.m.morph
            angle: mi.m.angle
            color: mi.fill
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.fill: parent
            anchors.topMargin: 3
            anchors.bottomMargin: -3
            radius: miSpring.value
            color: Qt.alpha(Colors.shadow, 0.35)
            opacity: mi.m.bgO
            visible: opacity > 0.01
        }

        Rectangle {
            anchors.fill: parent
            radius: miSpring.value
            color: mi.fill
            opacity: mi.m.bgO
            visible: opacity > 0.01
        }

        Item {
            anchors.fill: parent
            clip: true

            Row {
                id: miRow
                anchors.verticalCenter: parent.verticalCenter
                x: 15
                spacing: 12

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    horizontalAlignment: Text.AlignHCenter
                    content: mi.icon
                    iconSize: miRipple.containsMouse ? 24 : 22
                    color: mi.ink
                    opacity: mi.m.io
                    Behavior on iconSize { SpatialAnim { speed: "fast" } }
                }

                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: mi.label
                    size: 15
                    weight: mi.primary ? 600 : 500
                    color: mi.ink
                    opacity: mi.m.lo
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24; height: 24
                    radius: 8
                    color: Qt.alpha(mi.ink, 0.14)
                    opacity: mi.m.lo

                    CustomText {
                        anchors.centerIn: parent
                        content: mi.key
                        size: 12; weight: 700
                        color: mi.ink
                    }
                }
            }
        }

        RippleEffect {
            id: miRipple
            anchors.fill: parent
            radius: miSpring.value
            hoverColor: Qt.alpha(mi.ink, 0.08)
            rippleColor: Qt.alpha(mi.ink, 0.20)
            onClicked: mi.activated()
        }
    }
}
