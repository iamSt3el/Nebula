pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Scope {
    id: scope

    property string path: ""
    property bool shown: false
    property bool alive: false
    property bool hovered: false
    property var shotScreen: null
    property var fromRect: null
    property int stamp: 0
    property real life: 0
    property real bytes: 0
    property int pixelW: 0
    property int pixelH: 0
    readonly property int lifeMs: 6000

    readonly property string metaText: {
        const parts = []
        if (scope.pixelW > 0 && scope.pixelH > 0)
            parts.push(scope.pixelW + " × " + scope.pixelH)
        const b = ServiceTools.humanBytes(scope.bytes)
        if (b !== "")
            parts.push(b)
        return parts.join(" · ")
    }
    readonly property string displayPath: scope.path.startsWith(Paths.home + "/")
        ? "~" + scope.path.slice(Paths.home.length) : scope.path
    readonly property string folder: scope.path.replace(/\/[^/]*$/, "")

    function pickScreen(r) {
        if (r) {
            const cx = r.x + r.w / 2, cy = r.y + r.h / 2
            const s = Quickshell.screens.find(s => cx >= s.x && cx < s.x + s.width && cy >= s.y && cy < s.y + s.height)
            if (s)
                return s
        }
        const name = Hyprland.focusedMonitor?.name ?? ""
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null
    }

    function readInfo(text) {
        const lines = (text ?? "").trim().split("\n")
        scope.bytes = parseInt(lines[0]) || 0
        const n = lines.slice(1).join(" ").trim().split(/\s+/).map(Number)
        if (n.length >= 8) {
            const w = ((n[0] << 24) | (n[1] << 16) | (n[2] << 8) | n[3]) >>> 0
            const h = ((n[4] << 24) | (n[5] << 16) | (n[6] << 8) | n[7]) >>> 0
            if (w > 0 && w < 100000 && h > 0 && h < 100000) {
                scope.pixelW = w
                scope.pixelH = h
            }
        }
    }

    function dismiss() {
        lifeAnim.stop()
        scope.shown = false
    }

    function finishLeave() {
        if (!scope.shown)
            scope.alive = false
    }

    Connections {
        target: GlobalStates
        function onAreaSelectOpenChanged() {
            if (!GlobalStates.areaSelectOpen)
                return
            scope.dismiss()
            scope.alive = false
        }
    }

    Connections {
        target: ServiceTools
        function onScreenshotReady(p) {
            const r = ServiceTools.lastShotRect
            const s = scope.pickScreen(r)
            scope.shotScreen = s
            scope.fromRect = r && s ? { x: r.x - s.x, y: r.y - s.y, w: r.w, h: r.h }
                                    : { x: 0, y: 0, w: s?.width ?? 1920, h: s?.height ?? 1080 }
            scope.bytes = 0
            scope.pixelW = 0
            scope.pixelH = 0
            scope.hovered = false
            scope.life = 0
            lifeAnim.stop()
            scope.path = p
            scope.stamp++
            infoProc.command = ["sh", "-c", "stat -c %s \"$1\"; od -An -tu1 -j16 -N8 \"$1\"", "sh", p]
            infoProc.running = true
            scope.alive = true
            scope.shown = true
        }
    }

    Process {
        id: infoProc
        stdout: StdioCollector {
            onStreamFinished: scope.readInfo(this.text)
        }
    }

    NumberAnimation {
        id: lifeAnim
        target: scope
        property: "life"
        from: 0
        to: 1
        duration: scope.lifeMs
        paused: running && scope.hovered
        onFinished: scope.shown = false
    }

    Loader {
        active: scope.alive && scope.path !== "" && scope.shotScreen !== null
        visible: active

        sourceComponent: PanelWindow {
            id: win

            screen: scope.shotScreen
            anchors { left: true; right: true; top: true; bottom: true }
            color: "transparent"
            WlrLayershell.namespace: "quickshell:screenshotPreview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            mask: Region { item: cardBg }

            readonly property int cardW: 440
            readonly property int pad: 10
            readonly property real aspect: img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight : 16 / 9
            readonly property int shotW: win.cardW - win.pad * 2
            readonly property int shotH: Math.round(Math.max(150, Math.min(300, win.shotW / win.aspect)))
            readonly property int cardH: win.pad + win.shotH + 10 + statusRow.implicitHeight + win.pad + 2
            readonly property int cardX: Math.round(win.width - 16 - win.cardW + win.slide)
            readonly property int cardY: win.height - 16 - win.cardH
            readonly property var from: scope.fromRect ?? { x: 0, y: 0, w: win.width, h: win.height }

            property real t: 0
            property real slide: 0
            property real cardOp: 0
            property real chromeOp: 0
            property real statusOp: 0
            property real barRise: 12
            property real leaveOp: 1
            property bool started: false
            readonly property bool open: scope.shown
            readonly property bool pointerIn: cardHover.hovered || shotHover.hovered
            onPointerInChanged: scope.hovered = win.pointerIn

            function lerp(a, b) { return Math.round(a + (b - a) * win.t) }

            function arrive() {
                leaveAnim.stop()
                win.t = 0
                win.slide = 0
                win.cardOp = 0
                win.chromeOp = 0
                win.statusOp = 0
                win.barRise = 12
                win.leaveOp = 1
                win.started = true
                arriveAnim.restart()
            }

            function tryArrive() {
                if (win.open && !win.started && img.status !== Image.Loading && img.status !== Image.Null)
                    win.arrive()
            }

            onOpenChanged: {
                if (win.open) {
                    win.tryArrive()
                } else {
                    arriveAnim.stop()
                    leaveAnim.restart()
                }
            }

            Connections {
                target: scope
                function onStampChanged() {
                    win.started = false
                    win.tryArrive()
                }
            }

            SequentialAnimation {
                id: arriveAnim
                NumberAnimation {
                    target: win; property: "t"; to: 1
                    duration: M3Motion.scaled(560)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
                }
                ScriptAction { script: lifeAnim.restart() }
                ParallelAnimation {
                    NumberAnimation {
                        target: win; property: "cardOp"; to: 1
                        duration: M3Motion.scaled(160)
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: M3Motion.scaled(40) }
                        EffectsAnim { target: win; property: "chromeOp"; to: 1 }
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: M3Motion.scaled(80) }
                        SpatialAnim { target: win; property: "barRise"; to: 0; speed: "fast" }
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: M3Motion.scaled(140) }
                        EffectsAnim { target: win; property: "statusOp"; to: 1 }
                    }
                }
            }

            SequentialAnimation {
                id: leaveAnim
                ParallelAnimation {
                    EffectsAnim { target: win; property: "chromeOp"; to: 0; speed: "fast" }
                    EffectsAnim { target: win; property: "statusOp"; to: 0; speed: "fast" }
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: win; property: "slide"; to: win.cardW + 32
                        duration: M3Motion.scaled(300)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.3, 0, 0.8, 0.15, 1, 1]
                    }
                    NumberAnimation {
                        target: win; property: "leaveOp"; to: 0
                        duration: M3Motion.scaled(300)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.6, 0, 1, 1, 1, 1]
                    }
                }
                ScriptAction { script: Qt.callLater(scope.finishLeave) }
            }

            Rectangle {
                id: cardBg
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                x: win.cardX
                y: win.cardY
                width: win.cardW
                height: win.cardH
                radius: 28
                color: Colors.surfaceContainerLow
                opacity: win.cardOp * win.leaveOp

                HoverHandler { id: cardHover }

                RowLayout {
                    id: statusRow
                    anchors {
                        left: parent.left; right: parent.right; bottom: parent.bottom
                        leftMargin: win.pad + 6; rightMargin: win.pad + 6; bottomMargin: win.pad + 2
                    }
                    spacing: 8
                    opacity: win.statusOp

                    MaterialIconSymbol {
                        content: "check"
                        iconSize: 16
                        customColor: Colors.primary
                    }
                    CustomText {
                        content: "Copied"
                        size: 12
                        weight: 600
                    }
                    CustomText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        content: scope.displayPath
                        size: 12
                        customColor: Colors.surfaceVariantText
                        elide: Text.ElideMiddle
                    }
                }
            }

            ClippingRectangle {
                id: shot
                x: win.lerp(win.from.x, win.cardX + win.pad)
                y: win.lerp(win.from.y, win.cardY + win.pad)
                width: win.lerp(win.from.w, win.shotW)
                height: win.lerp(win.from.h, win.shotH)
                radius: 4 + 16 * win.t
                color: Qt.alpha(Colors.surfaceContainerHighest, win.cardOp)
                opacity: win.started ? win.leaveOp : 0

                HoverHandler { id: shotHover }

                Image {
                    id: img
                    anchors.fill: parent
                    source: scope.path
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    mipmap: true
                    sourceSize.width: Math.min(2560, Math.max(880, Math.round(scope.fromRect?.w ?? 880)))
                    onStatusChanged: win.tryArrive()
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: win.t >= 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", scope.path])
                        scope.dismiss()
                    }
                }

                Rectangle {
                    anchors { left: parent.left; top: parent.top; margins: 10 }
                    visible: scope.metaText !== ""
                    width: metaLabel.implicitWidth + 20
                    height: 26
                    radius: 10
                    color: Qt.alpha(Colors.surfaceContainerLowest, 0.8)
                    opacity: win.chromeOp

                    CustomText {
                        id: metaLabel
                        anchors.centerIn: parent
                        content: scope.metaText
                        size: 11
                        weight: 600
                    }
                }

                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 36
                    height: 36
                    radius: 18
                    color: Qt.alpha(Colors.surfaceContainerLowest, closeRipple.containsMouse ? 0.95 : 0.8)
                    opacity: win.chromeOp

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Colors.primary
                            strokeWidth: 2.5
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 18; centerY: 18
                                radiusX: 15; radiusY: 15
                                startAngle: -90
                                sweepAngle: 360 * (1 - scope.life)
                            }
                        }
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "close"
                        iconSize: 16
                        customColor: Colors.surfaceText
                    }

                    RippleEffect {
                        id: closeRipple
                        anchors.fill: parent
                        radius: 18
                        enabled: win.chromeOp > 0.5
                        hoverColor: Qt.alpha(Colors.surfaceText, 0.10)
                        rippleColor: Qt.alpha(Colors.surfaceText, 0.20)
                        onClicked: scope.dismiss()
                    }
                }

                Rectangle {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 - win.barRise }
                    width: tools.implicitWidth + 8
                    height: 48
                    radius: 24
                    color: Colors.surfaceContainerHighest
                    opacity: win.chromeOp
                    enabled: win.chromeOp > 0.5

                    Row {
                        id: tools
                        anchors.centerIn: parent
                        spacing: 4

                        M3Button {
                            size: "small"
                            variant: "filled"
                            icon: "edit"
                            label: "Edit"
                            onClicked: {
                                ServiceTools.editScreenshot(scope.path)
                                scope.dismiss()
                            }
                        }
                        PreviewToolButton {
                            icon: "text_fields"
                            tip: "Copy text"
                            onClicked: {
                                ServiceTools.ocrFile(scope.path)
                                scope.dismiss()
                            }
                        }
                        PreviewToolButton {
                            icon: "folder_open"
                            tip: "Show in folder"
                            onClicked: {
                                Quickshell.execDetached(["xdg-open", scope.folder])
                                scope.dismiss()
                            }
                        }
                        PreviewToolButton {
                            icon: "delete"
                            ink: Colors.error
                            tip: "Delete"
                            onClicked: {
                                ServiceTools.deleteScreenshot(scope.path)
                                scope.dismiss()
                            }
                        }
                    }
                }
            }
        }
    }
}
