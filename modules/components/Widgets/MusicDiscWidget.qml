import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Bar
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "musicDisc"
    sizing: "square"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(2))
    defaultPos: Qt.point(475, 165)

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, art.shape, titleText, artistText)
    }


    WidgetCard {
        anchors.fill: parent

        Item {
            id: disc
            width: root.px(140)
            height: root.px(140)
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.px(10)

            MaterialShapes.ShapeCanvas {
                id: ring
                anchors.fill: parent
                roundedPolygon: art.shape
                color: "transparent"
                strokeProgress: m.progress
                strokeWidth: root.px(4)
                strokeColor: m.playing ? Colors.primary : Colors.outline
                strokeTrackColor: Colors.surfaceContainerHighest
            }

            MusicShapeArt {
                id: art
                anchors.centerIn: parent
                width: root.px(116)
                height: root.px(116)
                decode: 256
                round: !m.playing
                dim: m.playing ? 0 : 1
            }

            MouseArea {
                anchors.fill: art
                enabled: m.playing && m.canToggle
                cursorShape: Qt.PointingHandCursor
                onClicked: m.toggle()
            }

            MusicShapeButton {
                anchors.centerIn: parent
                visible: !m.playing && m.hasTrack
                icon: "play_arrow"
                shape: "sunny"
                pressShape: "cookie9"
                side: root.px(56)
                iconSize: root.px(28)
                tone: Colors.primary
                iconColor: Colors.primaryText
                usable: m.canToggle
                onTapped: m.toggle()
            }

            MusicRingSeek {
                anchors.fill: parent
                ring: ring
                enabled: m.canSeek
                shown: m.progress
                reach: root.px(10)
                dot: root.px(12)
                onAtChanged: m.dragTo = at
                onDropped: f => m.seek(f)
            }
        }

        MusicShapeButton {
            x: root.px(12)
            y: parent.height - root.px(44)
            icon: "skip_previous"
            shape: "clover4"
            side: root.px(34)
            iconSize: root.px(18)
            tone: Colors.secondaryContainer
            iconColor: Colors.secondaryContainerText
            usable: m.canPrevious
            onTapped: m.previous()
        }

        Column {
            x: root.px(50)
            y: parent.height - root.px(42)
            width: parent.width - root.px(100)
            spacing: 1

            CustomText {
                id: titleText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: m.hasTrack ? m.title : "Nothing playing"
                size: root.px(13)
                weight: 600
                customColor: m.playing ? Colors.surfaceText : Colors.surfaceVariantText
            }
            CustomText {
                id: artistText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: !m.hasTrack ? "" : m.dragging ? m.elapsedText + " / " + m.lengthText : m.playing ? m.artist : "Paused · " + m.elapsedText
                size: root.px(11)
                customColor: m.playing ? Colors.surfaceVariantText : Colors.outline
            }
        }

        MusicShapeButton {
            x: parent.width - root.px(46)
            y: parent.height - root.px(44)
            icon: "skip_next"
            shape: "clover4"
            side: root.px(34)
            iconSize: root.px(18)
            tone: Colors.secondaryContainer
            iconColor: Colors.secondaryContainerText
            usable: m.canNext
            onTapped: m.next()
        }
    }
}
