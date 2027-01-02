import QtQuick
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "musicTicket"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(585, 605)
    backdrop: false

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property bool wide: root.width / root.k >= 400
    readonly property bool tall: root.compact && root.rows > 2
    readonly property real stub: root.px(root.compact ? 88 : root.wide ? 142 : 122)
    readonly property real perf: (root.compact ? root.height : root.width) - root.stub
    readonly property real notch: root.px(11)
    readonly property real r: WidgetSizes.radius
    readonly property real inset: root.px(root.compact ? 16 : 20)
    readonly property string outline: {
        const w = root.width, h = root.height, p = root.perf, n = root.notch, r = root.r
        const turn = (x, y) => ` A ${r} ${r} 0 0 1 ${x} ${y}`
        const bite = (x, y) => ` A ${n} ${n} 0 0 0 ${x} ${y}`
        return root.compact
            ? `M ${r} 0 H ${w - r}` + turn(w, r) + ` V ${p - n}` + bite(w, p + n) + ` V ${h - r}` + turn(w - r, h)
                + ` H ${r}` + turn(0, h - r) + ` V ${p + n}` + bite(0, p - n) + ` V ${r}` + turn(r, 0) + " Z"
            : `M ${r} 0 H ${p - n}` + bite(p + n, 0) + ` H ${w - r}` + turn(w, r) + ` V ${h - r}` + turn(w - r, h)
                + ` H ${p + n}` + bite(p - n, h) + ` H ${r}` + turn(0, h - r) + ` V ${r}` + turn(r, 0) + " Z"
    }
    readonly property color paper: Colors.surfaceContainerLowest
    readonly property color ink: Colors.surfaceText
    readonly property color accent: Colors.primary
    readonly property var bars: [3, 4, 2, 2, 2, 1, 2, 3, 2, 2, 4, 1, 2, 3, 3, 2, 2, 4, 1, 3, 1, 1, 3, 2, 1, 2, 4, 1]

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, null, "", title, artistText)
    }


    component Field: Column {
        id: fld
        property string k: ""
        property string v: ""
        spacing: 1

        CustomText { content: fld.k; size: root.px(9); weight: 700; font.letterSpacing: 1.4; customColor: Colors.primary }
        CustomText { content: fld.v; size: root.px(12); weight: 600; customColor: Colors.surfaceText; width: fld.width }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.paper
            strokeColor: Colors.outlineVariant
            strokeWidth: 1
            PathSvg { path: root.outline }
        }
        ShapePath {
            strokeColor: Qt.alpha(root.ink, 0.35)
            strokeWidth: 2
            strokeStyle: ShapePath.DashLine
            dashPattern: [2, 2]
            fillColor: "transparent"
            startX: root.compact ? root.notch + 6 : root.perf
            startY: root.compact ? root.perf : root.notch + 6
            PathLine {
                x: root.compact ? root.width - root.notch - 6 : root.perf
                y: root.compact ? root.perf : root.height - root.notch - 6
            }
        }
    }

    Item {
        id: main
        x: root.inset
        y: root.px(root.compact ? 14 : 18)
        width: (root.compact ? root.width : root.perf) - root.inset * 2
        height: (root.compact ? root.perf : root.height) - y * 2

        CustomText {
            id: admit
            width: parent.width
            content: root.wide || root.tall ? "ADMIT ONE" + (root.wide ? m.playing ? " · NOW PLAYING" : " · PAUSED" : "") : m.playing ? "NOW PLAYING" : "PAUSED"
            size: root.px(10)
            weight: 700
            font.letterSpacing: 2
            customColor: root.accent
        }
        CustomText {
            id: title
            y: admit.height + root.px(4)
            width: parent.width
            content: m.title
            family: root.display
            renderType: Text.QtRendering
            size: root.px(root.wide ? 28 : 22)
            weight: 400
            customColor: root.ink
        }
        CustomText {
            id: artistText
            anchors.top: title.bottom
            width: parent.width
            content: m.artist
            size: root.px(root.compact ? 12 : 14)
            weight: 500
            customColor: root.ink
        }

        Row {
            visible: !root.compact
            y: main.height - height
            width: parent.width
            spacing: root.px(14)

            Field { width: (main.width - root.px(14)) * (root.wide ? 0.42 : 0.62); k: "ALBUM"; v: m.albumShown !== "" ? m.albumShown : "—" }
            Field { visible: root.wide; width: main.width * 0.28; k: "PLAYER"; v: m.source !== "" ? m.source : "—" }
            Field { width: main.width * (root.wide ? 0.2 : 0.3); k: "LENGTH"; v: m.lengthText }
        }

        Column {
            visible: root.tall
            y: main.height - height
            width: parent.width
            spacing: root.px(6)

            Field { width: parent.width; k: "ALBUM"; v: m.albumShown !== "" ? m.albumShown : "—" }
            Row {
                width: parent.width
                Field { width: parent.width * 0.6; k: "PLAYER"; v: m.source !== "" ? m.source : "—" }
                Field { width: parent.width * 0.4; k: "LENGTH"; v: m.lengthText }
            }
        }
    }

    Column {
        x: root.compact ? 0 : root.perf
        y: root.compact ? root.perf + (root.stub - height) / 2 : (root.height - height) / 2
        width: root.compact ? root.width : root.stub
        spacing: root.px(root.compact ? 6 : 8)

        CustomText {
            visible: !root.compact
            anchors.horizontalCenter: parent.horizontalCenter
            content: "TIME"
            size: root.px(9)
            weight: 700
            font.letterSpacing: 1.6
            customColor: root.accent
        }
        CustomText {
            visible: !root.compact
            anchors.horizontalCenter: parent.horizontalCenter
            content: m.elapsedText
            family: root.display
            renderType: Text.QtRendering
            size: root.px(28)
            weight: 400
            customColor: root.accent
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: code.width
            height: code.height

            Row {
                id: code
                height: root.px(root.compact ? 22 : 30)
                readonly property real unit: (root.compact ? root.width - root.inset * 2 : root.stub - root.px(24)) / 120
                spacing: code.unit * 2

                Repeater {
                    model: root.bars

                    delegate: Rectangle {
                        required property int modelData
                        width: Math.max(1, modelData * code.unit)
                        height: code.height
                        color: x + width / 2 < m.progress * code.width ? root.ink : Qt.alpha(root.ink, 0.3)
                    }
                }
            }

            MusicScrub {
                anchors.fill: parent
                anchors.margins: -inset
                track: m
                inset: root.px(4)
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.px(root.compact ? 8 : 2)

            MusicButton { width: root.px(34); height: root.px(34); icon: "skip_previous"; iconSize: root.px(18); fg: root.ink; usable: m.canPrevious; onClicked: m.previous() }
            MusicButton { width: root.px(34); height: root.px(34); icon: m.playing ? "pause" : "play_arrow"; iconSize: root.px(18); fg: root.paper; bg: root.ink; usable: m.canToggle; onClicked: m.toggle() }
            MusicButton { width: root.px(34); height: root.px(34); icon: "skip_next"; iconSize: root.px(18); fg: root.ink; usable: m.canNext; onClicked: m.next() }
        }
    }
}
