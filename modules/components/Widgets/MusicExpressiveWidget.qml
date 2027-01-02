import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root
    configKey: "musicExpressive"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(2))
    defaultPos: Qt.point(145, 605)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, "square", title, artistText)
    }


    readonly property bool tall: root.compact && root.rows > 2
    readonly property real textX: root.tall ? root.px(16) : art.x + art.width + root.px(root.compact ? 12 : 16)
    readonly property real textW: root.width - root.textX - root.px(16)
    readonly property real barX: root.compact ? root.px(16) : root.textX
    readonly property real barW: root.width - root.barX - root.px(16)

    WidgetCard {
        anchors.fill: parent

        MusicArt {
            id: art
            x: root.px(14)
            y: root.px(14)
            width: root.tall ? root.width - root.px(28)
                 : root.compact ? root.px(62) : Math.min(root.height - root.px(28), root.width * 0.4)
            height: root.tall ? root.height - root.px(182) : width
            radius: root.px(root.compact && !root.tall ? 18 : 24)
            source: m.artUrl
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: chip
            visible: !root.compact && chipText.content !== ""
            x: root.textX
            y: root.px(16)
            width: Math.min(root.textW, chipText.implicitWidth + root.px(18))
            height: root.px(22)
            radius: root.px(11)
            color: Colors.secondaryContainer

            CustomText {
                id: chipText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, root.textW - root.px(18))
                content: [m.source, m.albumShown].filter(s => s !== "").join(" · ").toUpperCase()
                size: root.px(10)
                weight: 700
                font.letterSpacing: 0.8
                customColor: Colors.secondaryContainerText
            }
        }

        CustomText {
            id: title
            x: root.textX
            y: root.tall ? art.y + art.height + root.px(10) : root.px(root.compact ? 24 : 46)
            width: root.textW
            content: m.title
            family: root.display
            renderType: Text.QtRendering
            size: root.px(root.compact ? 18 : 21)
            weight: 400
        }
        CustomText {
            id: artistText
            x: root.textX
            anchors.top: title.bottom
            width: root.textW
            content: m.artist
            size: root.px(root.compact ? 12 : 13)
            customColor: Colors.surfaceVariantText
        }

        M3WavyProgressBar {
            id: wave
            x: root.barX
            y: root.tall ? title.y + root.px(48) : root.px(root.compact ? 90 : 100)
            width: root.barW
            height: root.px(14)
            progress: m.progress
            activeThickness: 4 * root.k
            trackThickness: 4 * root.k
            stopSize: root.px(4)
            trackGap: root.px(4)
            waveAmplitude: m.playing ? 3 * root.k : 0
            wavelength: root.px(18)
            activeColor: Colors.primary
            trackColor: Colors.secondaryContainer

            MouseArea {
                anchors.fill: parent
                anchors.margins: root.px(-6)
                enabled: m.canSeek
                cursorShape: m.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: mouse => m.seek(mouse.x / width)
            }
        }

        CustomText {
            x: root.barX
            y: wave.y + root.px(14)
            content: m.elapsedText
            size: root.px(10)
            customColor: Colors.outline
        }
        CustomText {
            x: root.barX + root.barW - width
            y: wave.y + root.px(14)
            content: m.lengthText
            size: root.px(10)
            customColor: Colors.outline
        }

        Row {
            x: root.barX + (root.barW - width) / 2
            y: root.height - height - root.px(10)
            spacing: root.px(root.compact ? 4 : 6)

            MusicButton {
                width: root.px(36)
                height: root.px(36)
                anchors.verticalCenter: parent.verticalCenter
                icon: "skip_previous"
                iconSize: root.px(24)
                usable: m.canPrevious
                onClicked: m.previous()
            }

            Item {
                width: root.px(root.compact ? 50 : 60)
                height: width
                opacity: m.canToggle ? 1 : 0.5

                HiResShape {
                    k: root.k
                    anchors.fill: parent
                    polygon: ShapeLibrary.get(m.playing ? "cookie9" : "circle")
                    color: Colors.primary
                }
                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: m.playing ? "pause" : "play_arrow"
                    iconSize: root.px(28)
                    customColor: Colors.primaryText
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: m.canToggle
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m.toggle()
                }
            }

            MusicButton {
                width: root.px(36)
                height: root.px(36)
                anchors.verticalCenter: parent.verticalCenter
                icon: "skip_next"
                iconSize: root.px(24)
                usable: m.canNext
                onClicked: m.next()
            }
            MusicButton {
                width: root.px(30)
                height: root.px(36)
                anchors.verticalCenter: parent.verticalCenter
                visible: root.width / root.k >= 400
                icon: "shuffle"
                iconSize: root.px(18)
                fg: m.shuffle ? Colors.tertiary : Colors.outline
                usable: m.canShuffle
                onClicked: m.toggleShuffle()
            }
        }
    }
}
