import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Bar

WidgetHost {
    id: root
    configKey: "musicPulse"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 935)
    backdropRadius: Math.min(root.width, root.height) / 2

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, null, "", titleText, artistText)
    }


    readonly property var frames: ["softBurst", "cookie9", "pentagon", "pill", "sunny", "cookie4", "oval"]
    property int frame: 0

    Timer {
        interval: 650
        repeat: true
        running: m.playing && !root.preview && root.visible
        onTriggered: root.frame = (root.frame + 1) % root.frames.length
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        GridLayout {
            anchors.fill: parent
            anchors.leftMargin: root.portrait ? 10 : 12
            anchors.rightMargin: root.portrait ? 10 : 16
            anchors.topMargin: root.portrait ? 12 : 0
            anchors.bottomMargin: root.portrait ? 18 : 0
            flow: root.portrait ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: root.portrait ? 2 : 1
            columns: root.portrait ? 1 : 2
            rowSpacing: 10
            columnSpacing: 12

            MusicShapeButton {
                Layout.alignment: Qt.AlignCenter
                icon: m.playing ? "pause" : "play_arrow"
                shape: m.playing ? root.frames[root.frame] : "circle"
                pressShape: "cookie12"
                side: 66
                iconSize: 28
                tone: m.playing ? Colors.primaryContainer : Colors.primary
                iconColor: m.playing ? Colors.primaryContainerText : Colors.primaryText
                usable: m.canToggle
                onTapped: m.toggle()
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignCenter
                spacing: 1

                CustomText {
                    id: titleText
                    Layout.fillWidth: true
                    horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                    wrapMode: root.portrait ? Text.WordWrap : Text.NoWrap
                    maximumLineCount: root.portrait ? 2 : 1
                    content: m.hasTrack ? m.title : "Nothing playing"
                    size: 14
                    weight: 600
                    customColor: m.playing ? Colors.surfaceText : Colors.surfaceVariantText
                }
                CustomText {
                    id: artistText
                    Layout.fillWidth: true
                    visible: m.hasTrack
                    horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                    wrapMode: root.portrait ? Text.WordWrap : Text.NoWrap
                    maximumLineCount: root.portrait ? 2 : 1
                    content: m.artist
                    size: 12
                    customColor: Colors.surfaceVariantText
                }
                CustomText {
                    Layout.fillWidth: true
                    visible: m.hasTrack
                    horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                    content: root.portrait ? m.elapsedText
                        : m.playing ? m.elapsedText + " / " + m.lengthText : "Paused · " + m.elapsedText
                    size: 11
                    weight: 600
                    customColor: m.playing ? Colors.primary : Colors.outline
                }

                M3WavyProgressBar {
                    Layout.fillWidth: true
                    Layout.topMargin: root.portrait ? 8 : 3
                    Layout.preferredHeight: 12
                    visible: m.hasTrack && Math.max(root.width, root.height) >= (root.portrait ? 300 : 400)
                    progress: m.progress
                    activeThickness: 4
                    trackThickness: 4
                    stopSize: 4
                    trackGap: 4
                    waveAmplitude: m.playing && !m.dragging ? 3 : 0
                    wavelength: 18
                    activeColor: Colors.primary
                    trackColor: Colors.secondaryContainer

                    MusicScrub {
                        anchors.fill: parent
                        anchors.margins: -inset
                        track: m
                        inset: 6
                    }
                }
            }
        }
    }
}
