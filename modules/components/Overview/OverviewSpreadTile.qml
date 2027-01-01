pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: tile

    required property var modelData
    required property int index
    property string mode: "mini"
    property rect realRect: Qt.rect(0, 0, 0, 0)
    property rect miniRect: Qt.rect(0, 0, 0, 0)
    property rect spreadRect: Qt.rect(0, 0, 0, 0)
    property real u: 1
    property bool snap: false
    property bool holdUntilReady: false
    property bool hidden: false
    property bool dimmed: false
    property bool picked: false
    property bool dragging: false
    property bool interactive: false
    property bool liveAllowed: false

    signal activated()
    signal dragStarted(real wx, real wy)
    signal dragMoved(real wx, real wy)
    signal dragEnded()

    readonly property var geo: tile.modelData?.lastIpcObject ?? null
    readonly property bool placed: !!tile.geo && !!tile.geo.size && tile.geo.size[0] > 0 && tile.geo.size[1] > 0
    readonly property string appId: ServiceApps.toplevelAppId(tile.modelData?.wayland)
    readonly property string title: tile.modelData?.title ?? ""
    readonly property bool ready: capture.hasContent

    property bool wanted: false
    property string lastMode: ""
    property rect fromRect: Qt.rect(0, 0, 0, 0)
    property rect toRect: Qt.rect(0, 0, 0, 0)
    property real alpha: 0

    M3Spring { id: motion; to: 1 }

    function targetFor(m) {
        return m === "real" ? tile.realRect : m === "spread" ? tile.spreadRect : tile.miniRect
    }

    function current() {
        const p = motion.value
        const f = tile.fromRect
        const t = tile.toRect
        return Qt.rect(f.x + (t.x - f.x) * p, f.y + (t.y - f.y) * p, f.width + (t.width - f.width) * p, f.height + (t.height - f.height) * p)
    }

    function go() {
        const next = tile.targetFor(tile.mode)
        if (motion.settled && next.x === tile.toRect.x && next.y === tile.toRect.y && next.width === tile.toRect.width && next.height === tile.toRect.height)
            return
        tile.fromRect = tile.current()
        tile.toRect = next
        if (tile.snap || M3Motion.speed <= 0) {
            motion.snap(1)
        } else {
            motion.snap(0)
            motion.driver.start()
        }
    }

    function shift(from) {
        const d = tile.snap ? 0 : tile.mode === "spread" ? (from === "mini" ? 40 : 0) + 30 * tile.index : 15 * tile.index
        if (tile.mode !== "mini") {
            tile.wanted = true
            fadeDelay.stop()
            fade.stop()
            tile.alpha = 1
        } else if (tile.snap) {
            fadeDelay.stop()
            fade.stop()
            tile.alpha = 0
        } else {
            fadeDelay.interval = d + 300
            fadeDelay.restart()
        }
        if (d > 0) {
            delay.interval = d
            delay.restart()
        } else {
            delay.stop()
            tile.go()
        }
    }

    function reflow() {
        if (tile.lastMode === tile.mode && !delay.running)
            tile.go()
    }

    onModeChanged: {
        const from = tile.lastMode
        tile.lastMode = tile.mode
        tile.shift(from)
    }
    onRealRectChanged: tile.reflow()
    onMiniRectChanged: tile.reflow()
    onSpreadRectChanged: tile.reflow()

    Component.onCompleted: {
        tile.lastMode = tile.mode
        const r = tile.targetFor(tile.mode)
        tile.fromRect = r
        tile.toRect = r
        motion.snap(1)
        tile.alpha = tile.mode === "mini" ? 0 : 1
        tile.wanted = tile.mode !== "mini"
    }

    Timer { id: delay; onTriggered: tile.go() }
    Timer { id: fadeDelay; onTriggered: fade.restart() }
    EffectsAnim { id: fade; target: tile; property: "alpha"; to: 0; speed: "fast" }

    property real hoverGrow: tileArea.containsMouse && tile.interactive && !tile.dragging ? 6 * tile.u : 0
    Behavior on hoverGrow { SpatialAnim { speed: "fast" } }

    readonly property real p: motion.value
    readonly property real aspectHW: tile.toRect.width > 0 ? tile.toRect.height / tile.toRect.width : 0.5625

    x: tile.fromRect.x + (tile.toRect.x - tile.fromRect.x) * tile.p - tile.hoverGrow
    y: tile.fromRect.y + (tile.toRect.y - tile.fromRect.y) * tile.p - tile.hoverGrow * tile.aspectHW
    width: Math.max(1, tile.fromRect.width + (tile.toRect.width - tile.fromRect.width) * tile.p + 2 * tile.hoverGrow)
    height: Math.max(1, tile.fromRect.height + (tile.toRect.height - tile.fromRect.height) * tile.p + 2 * tile.hoverGrow * tile.aspectHW)

    opacity: tile.hidden || !tile.placed ? 0
        : tile.alpha * (tile.holdUntilReady && !tile.ready ? 0 : 1) * (tile.dragging ? 0.35 : tile.dimmed ? 0.3 : 1)
    visible: tile.opacity > 0.001

    readonly property real labelTarget: tile.mode === "spread" && tile.interactive && tile.p > 0.92 ? 1 : 0
    property real labelIn: tile.labelTarget
    Behavior on labelIn { EffectsAnim { speed: "fast" } }

    ClippingRectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        radius: Math.min(16 * tile.u, tile.width * 0.06)
        color: Colors.surfaceContainerHigh

        ScreencopyView {
            id: capture
            anchors.fill: parent
            captureSource: tile.wanted ? (tile.modelData?.wayland ?? null) : null
            live: tile.liveAllowed && tile.mode !== "mini"
            paintCursor: false
            constraintSize: Qt.size(Math.ceil(Math.max(64, tile.realRect.width * 0.75)), Math.ceil(Math.max(36, tile.realRect.height * 0.75)))
        }

        Image {
            anchors.centerIn: parent
            width: Math.min(64 * tile.u, parent.width * 0.4, parent.height * 0.4)
            height: width
            visible: !capture.hasContent
            source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(tile.appId)?.icon, "image-missing")
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectFit
            mipmap: true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Math.min(16 * tile.u, tile.width * 0.06)
        color: "transparent"
        border.width: Math.max(2, 3 * tile.u)
        border.color: Colors.primary
        opacity: tile.interactive && (tile.picked || tileArea.containsMouse) && !tile.dragging ? 1 : 0
        Behavior on opacity { EffectsAnim { speed: "fast" } }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: chip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 10 * tile.u
        width: Math.min(chipRow.implicitWidth + 28 * tile.u, Math.max(tile.width, 200 * tile.u))
        height: 32 * tile.u
        radius: height / 2
        color: tile.picked ? Colors.primary : Qt.alpha(Colors.surfaceContainerHighest, 0.92)
        opacity: tile.labelIn
        visible: opacity > 0.01

        RowLayout {
            id: chipRow
            anchors.fill: parent
            anchors.leftMargin: 10 * tile.u
            anchors.rightMargin: 14 * tile.u
            spacing: 8 * tile.u

            Image {
                Layout.preferredWidth: 20 * tile.u
                Layout.preferredHeight: 20 * tile.u
                source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(tile.appId)?.icon, "image-missing")
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
                mipmap: true
            }

            CustomText {
                Layout.fillWidth: true
                content: tile.title !== "" ? tile.title : tile.appId
                size: Math.round(14 * tile.u)
                weight: 600
                elide: Text.ElideRight
                customColor: tile.picked ? Colors.primaryText : Colors.surfaceText
            }
        }
    }

    MouseArea {
        id: tileArea

        property point pressPos: Qt.point(0, 0)
        property bool armed: false

        anchors.fill: parent
        enabled: tile.interactive
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        onPressed: e => {
            if (e.button !== Qt.LeftButton)
                return
            tileArea.pressPos = Qt.point(e.x, e.y)
            tileArea.armed = true
        }
        onPositionChanged: e => {
            if (!tileArea.armed)
                return
            const pt = tileArea.mapToItem(null, e.x, e.y)
            if (!tile.dragging) {
                const dx = e.x - tileArea.pressPos.x
                const dy = e.y - tileArea.pressPos.y
                if (dx * dx + dy * dy < 36)
                    return
                tile.dragStarted(pt.x, pt.y)
            } else {
                tile.dragMoved(pt.x, pt.y)
            }
        }
        onReleased: e => {
            if (e.button === Qt.MiddleButton) {
                tile.modelData?.wayland?.close()
                return
            }
            tileArea.armed = false
            if (tile.dragging)
                tile.dragEnded()
            else
                tile.activated()
        }
        onCanceled: {
            tileArea.armed = false
            if (tile.dragging)
                tile.dragEnded()
        }
    }
}
