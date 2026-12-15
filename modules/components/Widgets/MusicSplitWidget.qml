import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Bar

WidgetHost {
    id: root
    configKey: "musicSplit"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1.5))
    defaultPos: Qt.point(585, 770)
    backdrop: false

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property color block: Colors.secondaryContainer
    readonly property color ink: Colors.secondaryContainerText
    readonly property real seam: 203

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, "square", title, artistText)
    }


    WidgetDesignStage {
        id: designStage
        anchors.fill: parent
        design: Qt.size(420, 145)

        MusicArt {
            id: art
            x: 0
            y: 0
            width: 200
            height: 145
            topLeftRadius: 72
            bottomLeftRadius: 72
            topRightRadius: 28
            bottomRightRadius: 28
            source: m.artUrl
        }

        Rectangle {
            id: info
            x: 206
            y: 0
            width: 214
            height: 145
            topLeftRadius: 28
            bottomLeftRadius: 28
            topRightRadius: 72
            bottomRightRadius: 72
            color: root.block

            CustomText {
                id: title
                x: 44
                y: 16
                width: info.width - 44 - 28
                content: m.title
                family: root.display
                renderType: Text.QtRendering
                size: 19
                weight: 400
                elide: Text.ElideRight
                customColor: Colors.surfaceText
            }

            CustomText {
                id: artistText
                x: 44
                anchors.top: title.bottom
                anchors.topMargin: 1
                width: title.width
                content: m.artist
                size: 12
                weight: 500
                elide: Text.ElideRight
                customColor: root.ink
            }

            M3WavyProgressBar {
                id: bar
                x: 44
                y: 70
                width: 140
                height: 14
                progress: m.progress
                waveAmplitude: m.playing ? 3 : 0
                wavelength: 22
                activeColor: Colors.secondary
                trackColor: Qt.alpha(root.ink, 0.25)

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    enabled: m.canSeek
                    cursorShape: m.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => m.seek((mouse.x - 6) / bar.width)
                }
            }

            Row {
                x: 44
                y: info.height - 14 - 36
                spacing: 6

                MusicButton {
                    width: 36
                    height: 36
                    icon: "skip_previous"
                    iconSize: 20
                    fg: root.ink
                    bg: Qt.alpha(root.ink, 0.14)
                    onClicked: m.previous()
                }
                MusicButton {
                    width: 36
                    height: 36
                    icon: "skip_next"
                    iconSize: 20
                    fg: root.ink
                    bg: Qt.alpha(root.ink, 0.14)
                    onClicked: m.next()
                }
            }

            CustomText {
                anchors.right: parent.right
                anchors.rightMargin: 28
                y: info.height - 14 - 26
                content: m.elapsedText + " / " + m.lengthText
                size: 11
                weight: 500
                customColor: root.ink
                font.features: { "tnum": 1 }
            }
        }

        MusicShapeButton {
            x: root.seam - 35
            y: 38
            side: 70
            icon: m.playing ? "pause" : "play_arrow"
            shape: "scallop"
            pressShape: "cookie9"
            iconSize: 32
            tone: Colors.secondary
            iconColor: Colors.secondaryText
            onTapped: m.toggle()
        }
    }
}
