import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Bar

WidgetHost {
    id: root
    configKey: "musicSplit"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(585, 770)
    backdrop: false

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property color block: Colors.secondaryContainer
    readonly property color ink: Colors.secondaryContainerText
    readonly property bool tall: root.compact && root.rows > 2
    readonly property bool wide: root.width / root.k >= 400
    readonly property real gap: root.px(6)
    readonly property real cut: Math.round(((root.compact ? root.height : root.width) - root.gap) * (root.compact ? 0.48 : root.wide ? 0.483 : 0.44))
    readonly property real outer: Math.min(root.px(72), Math.min(root.width, root.height) * 0.36)
    readonly property real near: root.px(28)

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, "square", title, artistText)
    }


    MusicArt {
        id: art
        width: root.compact ? root.width : root.cut
        height: root.compact ? root.cut : root.height
        topLeftRadius: root.outer
        topRightRadius: root.compact ? root.outer : root.near
        bottomLeftRadius: root.compact ? root.near : root.outer
        bottomRightRadius: root.near
        source: m.artUrl
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: info
        x: root.compact ? 0 : root.cut + root.gap
        y: root.compact ? root.cut + root.gap : 0
        width: root.width - x
        height: root.height - y
        topLeftRadius: root.near
        topRightRadius: root.compact ? root.near : root.outer
        bottomLeftRadius: root.compact ? root.outer : root.near
        bottomRightRadius: root.outer
        color: root.block

        readonly property real padL: root.px(root.compact ? 48 : 44)
        readonly property real padR: root.px(root.compact ? 48 : root.wide ? 28 : 16)
        readonly property real headY: root.compact ? root.px(root.tall ? 42 : 36) : (height - root.px(118)) / 2

        CustomText {
            id: title
            x: info.padL
            y: info.headY
            width: info.width - info.padL - info.padR
            horizontalAlignment: root.compact ? Text.AlignHCenter : Text.AlignLeft
            content: m.title
            family: root.display
            renderType: Text.QtRendering
            size: root.px(root.wide ? 19 : 16)
            weight: 400
            elide: Text.ElideRight
            customColor: Colors.surfaceText
        }
        CustomText {
            id: artistText
            x: info.padL
            anchors.top: title.bottom
            anchors.topMargin: 1
            width: title.width
            horizontalAlignment: title.horizontalAlignment
            content: m.artist
            size: root.px(12)
            weight: 500
            elide: Text.ElideRight
            customColor: root.ink
        }

        M3WavyProgressBar {
            id: bar
            visible: !root.compact || root.tall
            x: root.compact ? root.px(24) : info.padL
            y: info.headY + root.px(root.compact ? 46 : 54)
            width: info.width - x - (root.compact ? x : info.padR)
            height: root.px(14)
            progress: m.progress
            waveAmplitude: m.playing ? 3 * root.k : 0
            wavelength: root.px(22)
            activeThickness: 4 * root.k
            trackThickness: 4 * root.k
            stopSize: root.px(4)
            trackGap: root.px(4)
            activeColor: Colors.secondary
            trackColor: Qt.alpha(root.ink, 0.25)

            MouseArea {
                anchors.fill: parent
                anchors.margins: root.px(-6)
                enabled: m.canSeek
                cursorShape: m.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: mouse => m.seek((mouse.x - root.px(6)) / bar.width)
            }
        }

        MusicButton {
            id: back
            x: root.compact ? root.px(10) : info.padL
            y: info.headY + root.px(root.compact ? 0 : 82)
            width: root.px(36)
            height: root.px(36)
            icon: "skip_previous"
            iconSize: root.px(20)
            fg: root.ink
            bg: Qt.alpha(root.ink, 0.14)
            usable: m.canPrevious
            onClicked: m.previous()
        }
        MusicButton {
            x: root.compact ? info.width - width - root.px(10) : back.x + back.width + root.px(6)
            y: back.y
            width: root.px(36)
            height: root.px(36)
            icon: "skip_next"
            iconSize: root.px(20)
            fg: root.ink
            bg: Qt.alpha(root.ink, 0.14)
            usable: m.canNext
            onClicked: m.next()
        }

        CustomText {
            visible: !root.compact || root.tall
            x: root.compact ? (info.width - width) / 2 : info.width - info.padR - width
            y: root.compact ? bar.y + root.px(18) : back.y + (back.height - height) / 2
            content: root.wide || root.compact ? m.elapsedText + " / " + m.lengthText : m.elapsedText
            size: root.px(11)
            weight: 500
            customColor: root.ink
            font.features: { "tnum": 1 }
        }
    }

    MusicShapeButton {
        x: root.compact ? (root.width - side) / 2 : root.cut + root.gap / 2 - side / 2
        y: root.compact ? root.cut + root.gap / 2 - side / 2 : (root.height - side) / 2
        side: root.px(root.compact ? 60 : 70)
        icon: m.playing ? "pause" : "play_arrow"
        shape: "scallop"
        pressShape: "cookie9"
        iconSize: root.px(root.compact ? 28 : 32)
        tone: Colors.secondary
        iconColor: Colors.secondaryText
        usable: m.canToggle
        onTapped: m.toggle()
    }
}
