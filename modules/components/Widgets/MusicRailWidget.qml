import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Bar
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "musicRail"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(1), WidgetSizes.span(3))
    defaultPos: Qt.point(35, 165)
    backdropRadius: Math.min(root.width, root.height) / 2

    readonly property bool tight: Math.max(root.width, root.height) < 300
    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, "circle", null, null)
    }


    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        GridLayout {
            anchors.fill: parent
            anchors.topMargin: !root.portrait ? 0 : 12
            anchors.bottomMargin: !root.portrait ? 0 : 12
            anchors.leftMargin: !root.portrait ? 12 : 0
            anchors.rightMargin: !root.portrait ? 16 : 0
            flow: !root.portrait ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rows: !root.portrait ? 1 : 11
            columns: !root.portrait ? 11 : 1
            rowSpacing: 0
            columnSpacing: 0

            Item {
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: 66
                Layout.preferredHeight: 66

                MaterialShapes.ShapeCanvas {
                    id: ring
                    anchors.fill: parent
                    roundedPolygon: "circle"
                    color: "transparent"
                    strokeProgress: m.progress
                    strokeWidth: 3.5
                    strokeColor: m.playing ? Colors.primary : Colors.outline
                    strokeTrackColor: Colors.surfaceContainerHighest
                }

                MusicShapeArt {
                    id: art
                    anchors.centerIn: parent
                    width: 52
                    height: 52
                    decode: 128
                    round: true
                    dim: m.playing ? 0 : 1
                }

                MusicRingSeek {
                    anchors.fill: parent
                    ring: ring
                    enabled: m.canSeek
                    shown: m.progress
                    reach: 10
                    dot: 10
                    onAtChanged: m.dragTo = at
                    onDropped: f => m.seek(f)
                }
            }

            Item { Layout.fillHeight: root.portrait; Layout.fillWidth: !root.portrait }

            CustomText {
                Layout.alignment: Qt.AlignCenter
                visible: !root.tight
                content: m.hasTrack ? m.elapsedText : "--:--"
                size: 11
                weight: 600
                customColor: m.playing ? Colors.primary : Colors.outline
            }

            Item { Layout.fillHeight: root.portrait; Layout.fillWidth: !root.portrait }

            MusicShapeButton {
                Layout.alignment: Qt.AlignCenter
                visible: !root.tight
                icon: "skip_previous"
                shape: "clover4"
                side: 44
                iconSize: 20
                tone: Colors.secondaryContainer
                iconColor: Colors.secondaryContainerText
                usable: m.canPrevious
                onTapped: m.previous()
            }

            Item { Layout.fillHeight: root.portrait; Layout.fillWidth: !root.portrait }

            MusicShapeButton {
                Layout.alignment: Qt.AlignCenter
                icon: m.playing ? "pause" : "play_arrow"
                shape: m.playing ? "sunny" : "circle"
                pressShape: "cookie9"
                side: 64
                iconSize: 28
                tone: Colors.primary
                iconColor: Colors.primaryText
                usable: m.canToggle
                onTapped: m.toggle()
            }

            Item { Layout.fillHeight: root.portrait; Layout.fillWidth: !root.portrait }

            MusicShapeButton {
                Layout.alignment: Qt.AlignCenter
                visible: !root.tight
                icon: "skip_next"
                shape: "clover4"
                side: 44
                iconSize: 20
                tone: Colors.secondaryContainer
                iconColor: Colors.secondaryContainerText
                usable: m.canNext
                onTapped: m.next()
            }

            Item { Layout.fillHeight: root.portrait; Layout.fillWidth: !root.portrait }

            MusicIconToggle {
                Layout.alignment: Qt.AlignCenter
                visible: !root.tight
                kind: "shuffle"
                side: 30
            }
        }
    }
}
