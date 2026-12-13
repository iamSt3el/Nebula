import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

Item {
    id: root

    signal closed()

    implicitHeight: col.implicitHeight + 28

    readonly property string displayFamily: SettingsConfig.general?.displayFont || "Titan One"
    readonly property var focusedWs: Hyprland.focusedWorkspace
    readonly property int focusedId: root.focusedWs?.id ?? -1
    readonly property int count: {
        let n = SettingsConfig.general.workspaceCount ?? 5
        for (const w of Hyprland.workspaces.values) {
            if (w.id > 0 && w.id <= 10)
                n = Math.max(n, w.id)
        }
        if (root.focusedId > 0 && root.focusedId <= 10)
            n = Math.max(n, root.focusedId)
        return Math.max(4, Math.min(10, n))
    }
    readonly property var visibleIds: (Hyprland.monitors?.values ?? []).map(m => m.activeWorkspace?.id ?? -1)
    readonly property string centerName: {
        const ws = root.focusedWs
        if (!ws)
            return ""
        if (ws.name && ws.name !== String(ws.id))
            return ws.name
        const tops = ws.toplevels?.values ?? []
        if (tops.length === 0)
            return "Empty"
        const counts = {}
        let best = ""
        let bestN = 0
        for (const t of tops) {
            const c = t.lastIpcObject?.["class"] ?? t.wayland?.appId ?? ""
            if (c === "")
                continue
            counts[c] = (counts[c] ?? 0) + 1
            if (counts[c] > bestN) {
                best = c
                bestN = counts[c]
            }
        }
        if (best === "")
            return tops.length + (tops.length === 1 ? " window" : " windows")
        return DesktopEntries.heuristicLookup(best)?.name ?? best
    }

    property int hovered: -1
    property int aim: -1

    function go(id) {
        if (id === root.focusedId)
            return
        ServiceWorkspaces.activateWorkspaceId(id)
    }

    function step(d) {
        const from = root.aim > 0 ? root.aim
            : root.focusedId > 0 && root.focusedId <= root.count ? root.focusedId
            : d > 0 ? 0 : root.count + 1
        const next = ((from - 1 + d) % root.count + root.count) % root.count + 1
        root.aim = next
        aimHold.restart()
        root.go(next)
    }

    function focusWindow(t) {
        const raw = t.address ?? ""
        if (raw === "")
            return
        const a = raw.startsWith("0x") ? raw : "0x" + raw
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${a}" })`)
        root.closed()
    }

    Timer {
        id: aimHold
        interval: 450
        onTriggered: root.aim = -1
    }

    onVisibleChanged: if (root.visible) Hyprland.refreshToplevels()
    Component.onCompleted: Hyprland.refreshToplevels()

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                CustomText {
                    Layout.fillWidth: true
                    content: "Spin to a workspace"
                    size: 19
                    family: root.displayFamily
                    renderType: Text.QtRendering
                }
                CustomText {
                    Layout.fillWidth: true
                    content: "Scroll on the ring or press Super + number"
                    size: 12
                    customColor: Colors.surfaceVariantText
                }
            }

            M3IconButton {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                icon: "chevron_left"
                onClicked: root.step(-1)
            }
            M3IconButton {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                icon: "chevron_right"
                onClicked: root.step(1)
            }
        }

        Item {
            id: dial
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 300
            Layout.preferredHeight: 300

            readonly property real r: 118
            readonly property real cx: dial.width / 2
            readonly property real cy: dial.height / 2
            readonly property real slice: 360 / root.count

            MaterialShapes.ShapeCanvas {
                anchors.centerIn: parent
                width: 136
                height: 136
                roundedPolygon: ShapeLibrary.get("cookie12")
                color: Colors.primary
                rotation: Math.max(0, root.focusedId) * 30
                Behavior on rotation { SpatialAnim {} }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0

                CustomText {
                    Layout.alignment: Qt.AlignHCenter
                    content: root.focusedId > 0 ? String(root.focusedId) : "–"
                    size: 52
                    family: root.displayFamily
                    renderType: Text.QtRendering
                    customColor: Colors.primaryText
                }
                CustomText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: 96
                    horizontalAlignment: Text.AlignHCenter
                    content: root.centerName
                    size: 12
                    weight: 600
                    customColor: Colors.primaryText
                }
            }

            Repeater {
                model: root.count

                delegate: Item {
                    id: seg

                    required property int index

                    anchors.fill: parent

                    readonly property int wsId: seg.index + 1
                    readonly property var ws: ServiceWorkspaces.getWorkspace(seg.wsId)
                    readonly property bool here: seg.wsId === root.focusedId
                    readonly property bool other: !seg.here && root.visibleIds.indexOf(seg.wsId) >= 0
                    readonly property int wins: seg.ws?.toplevels?.values?.length ?? 0
                    readonly property bool hot: root.hovered === seg.wsId
                    property real sw: (seg.here ? 32 : seg.other || seg.wins > 0 ? 26 : 16) + (seg.hot ? 6 : 0)
                    Behavior on sw { SpatialAnim { speed: "fast" } }
                    readonly property real capDeg: (seg.sw / 2) / dial.r * 180 / Math.PI
                    readonly property real mid: -90 + (seg.index + 0.5) * dial.slice
                    readonly property real half: Math.max(0.5, dial.slice / 2 - 3 - seg.capDeg)
                    readonly property string fill: seg.here ? Colors.primary
                        : seg.other ? Colors.tertiaryContainer
                        : seg.wins > 0 ? Colors.secondaryContainer
                        : Colors.surfaceContainerHighest
                    readonly property string ink: seg.here ? Colors.primaryText
                        : seg.other ? Colors.tertiaryContainerText
                        : seg.wins > 0 ? Colors.secondaryContainerText
                        : Colors.outline
                    property color stroke: seg.fill
                    Behavior on stroke { EffectsColorAnim { speed: "fast" } }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: seg.stroke
                            strokeWidth: seg.sw
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap

                            PathAngleArc {
                                centerX: dial.cx
                                centerY: dial.cy
                                radiusX: dial.r
                                radiusY: dial.r
                                startAngle: seg.mid - seg.half
                                sweepAngle: seg.half * 2
                            }
                        }
                    }

                    Repeater {
                        model: Math.min(4, seg.wins)

                        delegate: Rectangle {
                            required property int index
                            readonly property real a: (seg.mid + (index - (Math.min(4, seg.wins) - 1) / 2) * 7) * Math.PI / 180
                            width: 6
                            height: 6
                            radius: 3
                            color: Colors.secondary
                            opacity: 0.8
                            x: dial.cx + (dial.r - 30) * Math.cos(a) - 3
                            y: dial.cy + (dial.r - 30) * Math.sin(a) - 3
                        }
                    }

                    CustomText {
                        x: dial.cx + dial.r * Math.cos(seg.mid * Math.PI / 180) - width / 2
                        y: dial.cy + dial.r * Math.sin(seg.mid * Math.PI / 180) - height / 2
                        content: String(seg.wsId)
                        size: 13
                        family: root.displayFamily
                        renderType: Text.QtRendering
                        customColor: seg.ink
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: root.hovered > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                property real acc: 0

                function idAt(mx, my) {
                    const d = Math.hypot(mx - dial.cx, my - dial.cy)
                    if (d < dial.r - 24 || d > dial.r + 24)
                        return -1
                    let a = Math.atan2(my - dial.cy, mx - dial.cx) * 180 / Math.PI + 90
                    while (a < 0)
                        a += 360
                    return Math.floor(a / dial.slice) % root.count + 1
                }

                onPositionChanged: e => root.hovered = idAt(e.x, e.y)
                onExited: root.hovered = -1
                onClicked: e => {
                    const id = idAt(e.x, e.y)
                    if (id > 0)
                        root.go(id)
                }
                onWheel: e => {
                    acc += e.angleDelta.y
                    while (acc >= 120) {
                        acc -= 120
                        root.step(-1)
                    }
                    while (acc <= -120) {
                        acc += 120
                        root.step(1)
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Repeater {
                model: [
                    { label: "Here", color: Colors.primary },
                    { label: "Other screen", color: Colors.tertiaryContainer },
                    { label: "Has windows", color: Colors.secondaryContainer },
                    { label: "Empty", color: Colors.surfaceContainerHighest }
                ]

                delegate: RowLayout {
                    required property var modelData
                    spacing: 5

                    Rectangle {
                        Layout.preferredWidth: 10
                        Layout.preferredHeight: 10
                        radius: 5
                        color: modelData.color
                    }
                    CustomText {
                        content: modelData.label
                        size: 11
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }

        CustomText {
            visible: (root.focusedWs?.toplevels?.values?.length ?? 0) === 0
            Layout.fillWidth: true
            content: "No windows here. Open an app or move one in with Super + Shift + number."
            wrapMode: Text.Wrap
            size: 12
            customColor: Colors.outline
        }

        Flow {
            id: chips
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: root.focusedWs?.toplevels ?? null

                delegate: Rectangle {
                    id: chip

                    required property var modelData

                    readonly property string cls: chip.modelData.lastIpcObject?.["class"] ?? chip.modelData.wayland?.appId ?? ""
                    readonly property string iconSrc: chip.cls !== "" && ServiceApps.list.length >= 0
                        ? IconUtil.themeIcon(DesktopEntries.heuristicLookup(chip.cls)?.icon ?? "", true) : ""

                    width: Math.min(chips.width, label.implicitWidth + 50)
                    height: 36
                    radius: chipMa.pressed ? 12 : 18
                    color: chipMa.containsMouse ? Colors.secondaryContainer : Colors.surfaceContainerHigh
                    Behavior on color { EffectsColorAnim { speed: "fast" } }
                    Behavior on radius { SpatialAnim { speed: "fast" } }

                    IconImage {
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        visible: chip.iconSrc !== ""
                        implicitSize: 24
                        source: chip.iconSrc
                    }
                    MaterialIconSymbol {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        visible: chip.iconSrc === ""
                        content: "web_asset"
                        iconSize: 20
                        customColor: Colors.surfaceVariantText
                    }
                    CustomText {
                        id: label
                        x: 38
                        width: chip.width - 50
                        anchors.verticalCenter: parent.verticalCenter
                        content: chip.modelData.title ?? ""
                        size: 12
                        weight: 500
                        customColor: chipMa.containsMouse ? Colors.secondaryContainerText : Colors.surfaceText
                    }

                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.focusWindow(chip.modelData)
                    }
                }
            }
        }
    }
}
