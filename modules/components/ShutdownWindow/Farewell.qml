pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../customComponents/LogoMotion.js" as Motion
import "../../utils/WindowRects.js" as WindowRects

Scope {
    id: root

    Component.onCompleted: ServiceFarewell.available = true

    IpcHandler {
        target: "farewell"

        function preview(): void {
            ServiceFarewell.run("preview")
        }
    }

    readonly property string label: {
        const a = ServiceFarewell.action
        if (a === "restart" || a === "firmware")
            return "Back in a moment"
        if (a === "logout")
            return "See you soon"
        const h = new Date().getHours()
        return h >= 20 || h < 5 ? "Goodnight" : "See you later"
    }

    Variants {
        model: ServiceFarewell.phase >= 2 ? Quickshell.screens : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:farewell"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            property real p: 0
            property bool built: false
            property var windows: []
            property var blocks: []
            property var home: null
            readonly property var wall: ServiceFarewell.walls[win.modelData.name] ?? null
            readonly property string wallUrl: win.wall ? String(win.wall.url) : ""
            readonly property point anchor: win.home
                ? Qt.point(win.home.x + win.home.w / 2, win.home.y + win.home.h / 2)
                : Qt.point(win.width / 2, win.height / 2)

            function collectWindows() {
                const W = win.width, H = win.height
                const mon = Hyprland.monitorFor(win.modelData)
                const list = WindowRects.onMonitor(Hyprland.toplevels.values, mon, W, H,
                                                   WindowRects.workspaceIds(mon, false), 8, 8).map(r => ({
                    x: r.x, y: r.y, w: r.w, h: r.h, floating: r.ipc.floating === true ? 1 : 0,
                    full: (r.ipc.fullscreen ?? 0) > 0, focus: r.toplevel.activated === true ? 1 : 0
                }))
                const full = list.find(w => w.full)
                if (full)
                    return [full]
                list.sort((a, b) => (a.floating - b.floating) || (a.focus - b.focus))
                return list.slice(-10)
            }

            function build() {
                if (win.built)
                    return
                const W = win.width, H = win.height
                const wins = win.collectWindows()
                const covered = wins.length === 1 && wins[0].full
                const raw = covered ? [] : (ServiceFarewell.blocks[win.modelData.name] ?? [])
                const plan = Motion.blockPlan(raw, W, H)
                win.windows = wins
                win.blocks = plan.others
                win.home = plan.home
                win.built = true
            }

            Connections {
                target: ServiceFarewell
                function onPhaseChanged() {
                    if (ServiceFarewell.phase === 3)
                        win.build()
                }
            }

            Timer {
                id: heldTimer
                interval: 34
                onTriggered: {
                    win.build()
                    ServiceFarewell.frameHeld()
                }
            }

            NumberAnimation {
                target: win
                property: "p"
                from: 0
                to: 1
                duration: ServiceFarewell.playMs
                running: ServiceFarewell.phase === 3
            }

            Rectangle {
                anchors.fill: parent
                visible: win.built
                color: "black"
            }

            Image {
                id: wallImg
                x: win.wall?.x ?? 0
                y: win.wall?.y ?? 0
                width: win.wall?.w ?? win.width
                height: win.wall?.h ?? win.height
                visible: win.built && win.wallUrl !== ""
                source: win.wallUrl
                cache: false
            }

            ScreencopyView {
                id: capture
                anchors.fill: parent
                captureSource: win.modelData
                live: false
                paintCursor: false
                opacity: 1 - Motion.seg(win.p, 0, 0.12)
                onHasContentChanged: if (hasContent) heldTimer.start()
            }

            Repeater {
                model: win.windows

                Item {
                    id: patch

                    required property var modelData

                    x: patch.modelData.x
                    y: patch.modelData.y
                    width: patch.modelData.w
                    height: patch.modelData.h
                    visible: capture.opacity > 0

                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                    }

                    ShaderEffectSource {
                        anchors.fill: parent
                        visible: win.wallUrl !== ""
                        sourceItem: wallImg
                        sourceRect: Qt.rect(patch.modelData.x - wallImg.x, patch.modelData.y - wallImg.y, patch.modelData.w, patch.modelData.h)
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: win.built
                color: "black"
                opacity: 0.55 * Motion.soft(Motion.seg(win.p, 0.08, 0.55)) + 0.45 * Motion.soft(Motion.seg(win.p, 0.55, 0.84))
            }

            Repeater {
                model: win.windows

                ClippingRectangle {
                    id: wp

                    required property var modelData
                    required property int index
                    readonly property real lag: Math.min(wp.index, 4) * 0.04
                    readonly property real t: Motion.emph(Motion.seg(win.p, wp.lag, 0.36 + wp.lag))
                    readonly property real k: 1 - 0.86 * wp.t

                    x: win.anchor.x + (wp.modelData.x - win.anchor.x) * wp.k
                    y: win.anchor.y + (wp.modelData.y - win.anchor.y) * wp.k
                    width: wp.modelData.w * wp.k
                    height: wp.modelData.h * wp.k
                    radius: 10 * wp.k
                    color: "transparent"
                    opacity: 1 - Motion.seg(wp.t, 0.45, 1)
                    visible: wp.opacity > 0.01

                    ShaderEffectSource {
                        anchors.fill: parent
                        sourceItem: capture
                        sourceRect: Qt.rect(wp.modelData.x, wp.modelData.y, wp.modelData.w, wp.modelData.h)
                        live: false
                    }
                }
            }

            Repeater {
                model: win.blocks

                ClippingRectangle {
                    id: bp

                    required property var modelData
                    readonly property bool merge: bp.modelData.merge
                    readonly property real t: bp.merge
                        ? Motion.emph(Motion.seg(win.p, 0.26 + bp.modelData.lag, 0.58 + bp.modelData.lag))
                        : Motion.accel(Motion.seg(win.p, 0.04 + bp.modelData.lag, 0.3 + bp.modelData.lag))

                    x: Motion.lerp(bp.modelData.x, bp.modelData.tx, bp.t)
                    y: Motion.lerp(bp.modelData.y, bp.modelData.ty, bp.t)
                    width: bp.modelData.w
                    height: bp.modelData.h
                    radius: bp.modelData.radius
                    color: "transparent"
                    opacity: bp.merge ? 1 - Motion.seg(bp.t, 0.55, 1) : 1
                    visible: bp.merge ? bp.opacity > 0.01 : bp.t < 1

                    ShaderEffectSource {
                        anchors.fill: parent
                        sourceItem: capture
                        sourceRect: Qt.rect(bp.modelData.x, bp.modelData.y, bp.modelData.w, bp.modelData.h)
                        live: false
                    }
                }
            }

            FarewellPill {
                id: pill
                hb: win.home
                p: win.p
                anchor: win.anchor
                areaW: win.width
                areaH: win.height
                built: win.built
                label: root.label
                face: ShaderEffectSource {
                    sourceItem: capture
                    sourceRect: Qt.rect(pill.hb.x, pill.hb.y, pill.hb.w, pill.hb.h)
                    live: false
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: ServiceFarewell.phase >= 4
                color: "black"
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                cursorShape: Qt.BlankCursor
            }
        }
    }
}
