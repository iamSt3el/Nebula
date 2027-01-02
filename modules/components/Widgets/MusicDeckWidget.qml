import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "musicDeck"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 825)
    backdrop: false
    outlined: false

    MusicNow { id: m; preview: root.preview }
    function handoffParts() {
        return m.handoff(root, art, "circle", titleText, artistText)
    }


    readonly property real along: Math.max(root.width, root.height)
    readonly property bool tight: root.along < 400
    readonly property bool tiny: root.along < 300
    readonly property real sideShare: root.tiny ? 0.5 : root.tight ? 0.6 : 0.85
    readonly property real cap: Math.min(root.width, root.height) / 2
    readonly property real inner: 14

    component Side: Rectangle {
        id: side
        property string icon: ""
        property bool leading: true
        property bool usable: true
        signal tapped

        Layout.preferredWidth: root.portrait ? -1 : Math.round(root.height * root.sideShare)
        Layout.preferredHeight: root.portrait ? Math.round(root.width * root.sideShare) : -1
        Layout.fillHeight: !root.portrait
        Layout.fillWidth: root.portrait
        topLeftRadius: side.leading ? root.cap : root.inner
        topRightRadius: (side.leading && root.portrait) || (!side.leading && !root.portrait) ? root.cap : root.inner
        bottomLeftRadius: (side.leading && !root.portrait) || (!side.leading && root.portrait) ? root.cap : root.inner
        bottomRightRadius: side.leading ? root.inner : root.cap
        color: sideArea.containsMouse ? Qt.lighter(Colors.secondaryContainer, 1.15) : Colors.secondaryContainer
        opacity: side.usable ? 1 : 0.5
        Behavior on color { EffectsColorAnim { speed: "fast" } }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: side.icon
            iconSize: root.tight ? 24 : 28
            fill: 1
            customColor: Colors.secondaryContainerText
        }

        MouseArea {
            id: sideArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: side.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: side.tapped()
        }
    }

    GridLayout {
        anchors.fill: parent
        flow: root.portrait ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rows: root.portrait ? 3 : 1
        columns: root.portrait ? 1 : 3
        rowSpacing: 6
        columnSpacing: 6

        Side {
            icon: "skip_previous"
            leading: true
            usable: m.canPrevious
            onTapped: m.previous()
        }

        ClippingRectangle {
            id: center
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: m.playing ? root.inner : root.cap
            color: m.playing ? Colors.surfaceContainerHigh : Colors.primary
            Behavior on radius { SpatialAnim {} }
            Behavior on color { EffectsColorAnim {} }

            readonly property color ink: m.playing ? Colors.surfaceText : Colors.primaryText
            readonly property color sub: m.playing ? Colors.surfaceVariantText : Qt.alpha(Colors.primaryText, 0.75)

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                y: root.portrait ? center.height - height : 0
                width: root.portrait ? center.width : center.width * m.progress
                height: root.portrait ? center.height * m.progress : center.height
                color: m.playing ? Colors.primaryContainer : Qt.darker(Colors.primary, 1.1)
                Behavior on width { enabled: !root.portrait && !m.dragging; SpatialAnim { speed: "slow" } }
                Behavior on height { enabled: root.portrait && !m.dragging; SpatialAnim { speed: "slow" } }
            }

            GridLayout {
                anchors.fill: parent
                anchors.leftMargin: root.portrait || root.tiny ? 8 : 16
                anchors.rightMargin: root.portrait || root.tiny ? 8 : 18
                anchors.topMargin: root.portrait && !root.tiny ? 16 : 0
                anchors.bottomMargin: root.portrait && !root.tiny ? 16 : 0
                flow: root.portrait ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rows: root.portrait ? 3 : 1
                columns: root.portrait ? 1 : 3
                rowSpacing: 10
                columnSpacing: 12

                MusicArt {
                    id: art
                    Layout.alignment: Qt.AlignCenter
                    Layout.preferredWidth: Math.round(Math.min(root.width, root.height) * 0.62)
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: width / 2
                    source: m.artUrl
                    opacity: m.playing ? 1 : 0.8

                    Rectangle {
                        anchors.fill: parent
                        visible: root.tight && m.hasTrack
                        radius: width / 2
                        color: Qt.alpha(m.playing ? Colors.surfaceContainerHigh : Colors.primary, 0.6)

                        MaterialIconSymbol {
                            anchors.centerIn: parent
                            content: m.playing ? "pause" : "play_arrow"
                            iconSize: 28
                            fill: 1
                            customColor: center.ink
                        }
                    }
                }

                ColumnLayout {
                    visible: !root.tiny
                    Layout.fillWidth: true
                    Layout.fillHeight: root.portrait
                    spacing: 2

                    CustomText {
                        id: titleText
                        Layout.fillWidth: true
                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                        wrapMode: root.portrait ? Text.WordWrap : Text.NoWrap
                        maximumLineCount: root.portrait ? 3 : 1
                        content: m.hasTrack ? m.title : "Nothing playing"
                        size: root.portrait ? 13 : 15
                        weight: 600
                        customColor: center.ink
                    }
                    CustomText {
                        id: artistText
                        Layout.fillWidth: true
                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                        wrapMode: root.portrait ? Text.WordWrap : Text.NoWrap
                        maximumLineCount: root.portrait ? 2 : 1
                        content: !m.hasTrack ? "" : root.portrait ? m.artist
                            : m.playing ? m.artist + " · " + m.elapsedText : "Paused at " + m.elapsedText
                        size: 12
                        customColor: center.sub
                    }
                }

                MaterialIconSymbol {
                    Layout.alignment: Qt.AlignCenter
                    visible: m.hasTrack && !root.tight
                    content: m.playing ? "pause" : "play_arrow"
                    iconSize: m.playing ? 26 : 30
                    fill: 1
                    customColor: center.ink
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: m.canToggle || m.canSeek
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                property real from: 0
                property bool scrubbed: false

                function along(e) {
                    return root.portrait ? height - e.y : e.x
                }

                onPressed: e => {
                    from = along(e)
                    scrubbed = false
                }
                onPositionChanged: e => {
                    if (!pressed || !m.canSeek || (!scrubbed && Math.abs(along(e) - from) < 8))
                        return
                    scrubbed = true
                    m.drag(along(e) / (root.portrait ? height : width))
                }
                onReleased: m.drop()
                onCanceled: m.dragTo = -1
                onClicked: if (!scrubbed) m.toggle()
            }
        }

        Side {
            icon: "skip_next"
            leading: false
            usable: m.canNext
            onTapped: m.next()
        }
    }
}
