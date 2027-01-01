import QtQuick
import Quickshell.Services.Mpris
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clusterListening"
    sizing: "fixed"
    tile: Qt.size(WidgetSizes.span(5), WidgetSizes.span(5.5))
    defaultPos: Qt.point(585, 165)
    backdropMask: maskTexture

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property real gap: WidgetSizes.gutter
    readonly property real r: WidgetSizes.radius

    readonly property rect nowBox: Qt.rect(0, 0, root.width, WidgetSizes.span(2.5))
    readonly property rect recentBox: Qt.rect(0, nowBox.height + root.gap, WidgetSizes.span(3), WidgetSizes.span(2))
    readonly property rect outBox: Qt.rect(recentBox.width + root.gap, recentBox.y, root.width - recentBox.width - root.gap, WidgetSizes.span(2))
    readonly property rect visBox: Qt.rect(0, recentBox.y + recentBox.height + root.gap, root.width, root.height - recentBox.y - recentBox.height - root.gap)

    MusicNow { id: m; preview: root.preview }

    readonly property var history: root.preview ? [
        { title: "Harbour Lights", artist: "Neon Harbor", artUrl: "", at: Date.now() - 4 * 60000 },
        { title: "Static Bloom", artist: "Coastal Static", artUrl: "", at: Date.now() - 11 * 60000 },
        { title: "Night Ferry", artist: "Low Tide", artUrl: "", at: Date.now() - 38 * 60000 }
    ] : ServiceMusicHistory.entries
    readonly property int historyCount: Math.min(3, root.history.length)

    readonly property var outputs: {
        if (root.preview)
            return [{ name: "Buds Pro", bt: true, node: null }, { name: "Speakers", bt: false, node: null }]
        const def = ServicePipewire.sink
        const list = ServicePipewire.sinks.filter(n => n !== def)
        if (def)
            list.unshift(def)
        return list.slice(0, 2).map(n => ({ name: n.description || n.nickname || n.name, bt: (n.name ?? "").startsWith("bluez"), node: n }))
    }
    readonly property int outputCount: root.outputs.length
    readonly property real volume: root.preview ? 0.64 : ServicePipewire.volume

    readonly property bool canLoop: !root.preview && ServiceMusic.loopSupported
    readonly property int loopState: root.preview ? MprisLoopState.Playlist : ServiceMusic.loopState
    readonly property int playerCount: root.preview ? 1 : Mpris.players.values.length

    function nextLoop() {
        if (!root.canLoop)
            return
        const s = root.loopState
        ServiceMusic.setLoopState(s === MprisLoopState.None ? MprisLoopState.Playlist
            : s === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None)
    }

    function nextPlayer() {
        const list = Mpris.players.values
        if (list.length < 2)
            return
        const i = list.indexOf(ServiceMusic.activePlayer)
        ServiceMusic.setActivePlayer(list[(i + 1) % list.length])
    }

    readonly property bool cavaOn: !root.preview && m.playing && root.visible

    QtObject {
        id: cavaHold
        property bool held: false

        function sync() {
            if (root.cavaOn && !cavaHold.held) {
                ServiceCava.retain()
                cavaHold.held = true
            } else if (!root.cavaOn && cavaHold.held) {
                ServiceCava.release()
                cavaHold.held = false
            }
        }

        Component.onCompleted: cavaHold.sync()
        Component.onDestruction: if (cavaHold.held) ServiceCava.release()
    }

    onCavaOnChanged: cavaHold.sync()

    Item {
        width: 0
        height: 0
        clip: true

        ShaderEffectSource {
            id: maskTexture
            width: root.width
            height: root.height
            textureSize: Qt.size(root.width, root.height)
            sourceItem: maskShapes
            hideSource: true
            live: WidgetSizes.blurBackground
        }
    }

    Item {
        id: maskShapes
        z: -3
        width: root.width
        height: root.height

        Repeater {
            model: [root.nowBox, root.recentBox, root.outBox, root.visBox]
            delegate: Rectangle {
                required property rect modelData
                required property int index
                x: modelData.x
                y: modelData.y
                width: modelData.width
                height: modelData.height
                radius: index === 3 ? height / 2 : root.r
                color: "white"
            }
        }
    }

    WidgetCard {
        id: nowCard
        x: root.nowBox.x
        y: root.nowBox.y
        width: root.nowBox.width
        height: root.nowBox.height

        MusicArt {
            id: art
            x: 16
            y: 16
            width: nowCard.height - 32
            height: width
            radius: 18
            source: m.artUrl
            opacity: m.hasTrack ? 1 : 0.6
        }

        Item {
            id: info
            anchors.left: art.right
            anchors.leftMargin: 18
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.top: parent.top
            anchors.topMargin: 16
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: deviceChip
                visible: root.outputCount > 0
                readonly property real maxW: info.width - sourceText.implicitWidth - 12
                width: deviceRow.implicitWidth + 22
                height: 28
                radius: 14
                color: Colors.surfaceContainerHighest

                Row {
                    id: deviceRow
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    MaterialIconSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        content: root.outputs[0]?.bt ? "headphones" : "speaker"
                        iconSize: 16
                        customColor: Colors.primary
                    }
                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, Math.min(implicitWidth, deviceChip.maxW - 44))
                        content: root.outputs[0]?.name ?? ""
                        size: 12
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            CustomText {
                id: sourceText
                anchors.right: parent.right
                anchors.verticalCenter: deviceChip.verticalCenter
                content: m.source
                size: 12
                customColor: Colors.outline
            }

            CustomText {
                id: title
                y: 40
                width: parent.width
                content: m.title
                family: root.display
                renderType: Text.QtRendering
                size: 30
                weight: 400
            }

            CustomText {
                anchors.top: title.bottom
                anchors.topMargin: 2
                width: parent.width
                content: m.artist
                size: 15
                customColor: Colors.surfaceVariantText
            }

            M3WavyProgressBar {
                id: wave
                anchors.bottom: times.top
                anchors.bottomMargin: 4
                width: parent.width
                height: 16
                progress: m.progress
                activeThickness: 4
                trackThickness: 4
                stopSize: 4
                trackGap: 4
                waveAmplitude: m.playing ? 3 : 0
                wavelength: 18
                activeColor: Colors.primary
                trackColor: Colors.surfaceContainerHighest

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    enabled: m.canSeek
                    cursorShape: m.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => m.seek(mouse.x / wave.width)
                }
            }

            Item {
                id: times
                anchors.bottom: controls.top
                anchors.bottomMargin: 12
                width: parent.width
                height: 14

                CustomText {
                    content: m.hasTrack ? m.elapsedText : "--:--"
                    size: 12
                    customColor: Colors.outline
                }
                CustomText {
                    anchors.right: parent.right
                    content: m.lengthText
                    size: 12
                    customColor: Colors.outline
                }
            }

            Row {
                id: controls
                anchors.bottom: parent.bottom
                width: parent.width
                height: 52
                spacing: 4

                ClusterButton {
                    width: 56
                    height: 52
                    icon: "skip_previous"
                    enabled: m.hasTrack
                    onClicked: m.previous()
                }
                ClusterButton {
                    width: 88
                    height: 52
                    radius: m.playing ? 16 : 26
                    icon: m.playing ? "pause" : "play_arrow"
                    iconSize: 26
                    bg: Colors.primary
                    fg: Colors.primaryText
                    enabled: m.hasTrack
                    onClicked: m.toggle()
                }
                ClusterButton {
                    width: 56
                    height: 52
                    icon: "skip_next"
                    enabled: m.hasTrack
                    onClicked: m.next()
                }
                Item {
                    width: Math.max(0, controls.width - 56 * 2 - 88 - 44 - controls.spacing * 4)
                    height: 1
                }
                ClusterButton {
                    width: 44
                    height: 52
                    icon: "shuffle"
                    iconSize: 20
                    bg: "transparent"
                    fg: m.shuffle ? Colors.tertiary : Colors.surfaceVariantText
                    enabled: !root.preview && ServiceMusic.shuffleSupported
                    onClicked: m.toggleShuffle()
                }
            }
        }

        MouseArea {
            anchors.fill: art
            enabled: m.hasTrack
            cursorShape: Qt.PointingHandCursor
            onClicked: m.toggle()
        }
    }

    WidgetCard {
        id: recentCard
        x: root.recentBox.x
        y: root.recentBox.y
        width: root.recentBox.width
        height: root.recentBox.height

        Item {
            id: recentHead
            x: 16
            y: 16
            width: recentCard.width - 32
            height: 24

            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "Recently played"
                size: 16
                weight: 500
            }
            CustomText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                content: root.historyCount > 0 ? root.historyCount + (root.historyCount === 1 ? " track" : " tracks") : ""
                size: 13
                customColor: Colors.outline
            }
        }

        CustomText {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 14
            visible: root.historyCount === 0
            content: "Tracks you play show up here"
            size: 13
            customColor: Colors.surfaceVariantText
        }

        Column {
            x: 16
            y: recentHead.y + recentHead.height + 8
            width: recentCard.width - 32
            spacing: 3

            Repeater {
                model: root.historyCount

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: entryRow
                    required property int index
                    readonly property var entry: root.history[index] ?? ({})
                    readonly property real outer: 16
                    readonly property real inner: 6
                    width: parent.width
                    height: 42
                    topLeftRadius: index === 0 ? outer : inner
                    topRightRadius: index === 0 ? outer : inner
                    bottomLeftRadius: index === root.historyCount - 1 ? outer : inner
                    bottomRightRadius: index === root.historyCount - 1 ? outer : inner
                    color: Colors.surfaceContainerHigh

                    MusicArt {
                        id: entryArt
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        radius: 10
                        decode: 96
                        source: entryRow.entry.artUrl ?? ""
                    }

                    Column {
                        anchors.left: entryArt.right
                        anchors.leftMargin: 10
                        anchors.right: agoText.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter

                        CustomText {
                            width: parent.width
                            content: entryRow.entry.title ?? ""
                            size: 13
                            weight: 500
                        }
                        CustomText {
                            width: parent.width
                            content: entryRow.entry.artist ?? ""
                            size: 11
                            customColor: Colors.surfaceVariantText
                        }
                    }

                    CustomText {
                        id: agoText
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        content: ServiceMusicHistory.ago(entryRow.entry.at ?? Date.now())
                        size: 11
                        customColor: Colors.outline
                    }
                }
            }
        }
    }

    WidgetCard {
        id: outCard
        x: root.outBox.x
        y: root.outBox.y
        width: root.outBox.width
        height: root.outBox.height

        Item {
            id: outHead
            x: 16
            y: 16
            width: outCard.width - 32
            height: 20

            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "Output"
                size: 16
                weight: 500
            }
            CustomText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                content: Math.round(root.volume * 100) + "%"
                size: 13
                customColor: Colors.surfaceVariantText
            }
        }

        Column {
            x: 16
            y: outHead.y + outHead.height + 8
            width: outCard.width - 32
            spacing: 3

            Repeater {
                model: root.outputCount

                Rectangle {
                    id: outRow
                    required property int index
                    readonly property var out: root.outputs[index] ?? ({})
                    readonly property bool current: index === 0
                    readonly property real outer: 14
                    readonly property real inner: 5
                    width: parent.width
                    height: 36
                    topLeftRadius: index === 0 ? outer : inner
                    topRightRadius: index === 0 ? outer : inner
                    bottomLeftRadius: index === root.outputCount - 1 ? outer : inner
                    bottomRightRadius: index === root.outputCount - 1 ? outer : inner
                    color: outRow.current ? Colors.primary
                        : outArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                    Behavior on color { EffectsColorAnim { speed: "fast" } }

                    MaterialIconSymbol {
                        id: outIcon
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        content: outRow.out.bt ? "headphones" : "speaker"
                        iconSize: 18
                        customColor: outRow.current ? Colors.primaryText : Colors.surfaceVariantText
                    }
                    CustomText {
                        anchors.left: outIcon.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        content: outRow.out.name ?? ""
                        size: 13
                        weight: outRow.current ? 500 : 400
                        customColor: outRow.current ? Colors.primaryText : Colors.surfaceText
                    }

                    MouseArea {
                        id: outArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !outRow.current && !root.preview
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (outRow.out.node) ServicePipewire.setAudioSink(outRow.out.node)
                    }
                }
            }
        }

        CustomText {
            x: 16
            y: outHead.y + outHead.height + 14
            width: outCard.width - 32
            visible: root.outputCount === 0
            content: "No audio output found"
            size: 13
            wrapMode: Text.WordWrap
            customColor: Colors.surfaceVariantText
        }

        M3Slider {
            x: 16
            width: outCard.width - 32
            height: 44
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            trackHeight: 36
            handleHeight: 44
            icon: ServicePipewire.muted ? "volume_off" : "volume_up"
            showValueLabel: false
            interactive: !root.preview
            progress: root.volume
            onMoved: v => ServicePipewire.setVolume(v)
        }
    }

    WidgetCard {
        id: visCard
        x: root.visBox.x
        y: root.visBox.y
        width: root.visBox.width
        height: root.visBox.height
        radius: height / 2

        Row {
            id: bars
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            height: 48
            spacing: 3

            readonly property var levels: root.cavaOn ? (ServiceCava.cavaData ?? []) : []
            readonly property var fake: [0.3, 0.55, 0.8, 0.6, 0.9, 0.7, 0.45, 0.65, 0.85, 0.5, 0.35, 0.6, 0.75, 0.4]

            Repeater {
                model: 28

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    required property int index
                    readonly property real level: {
                        if (root.preview)
                            return bars.fake[index % bars.fake.length]
                        const d = bars.levels
                        if (d.length === 0)
                            return 0.12
                        return Math.max(0.08, Math.min(1, d[Math.floor(index * d.length / 28)] ?? 0))
                    }
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: Math.max(6, bars.height * level)
                    radius: 2
                    color: m.playing ? Colors.primary : Colors.surfaceContainerHighest
                }
            }
        }

        Column {
            anchors.left: bars.right
            anchors.leftMargin: 20
            anchors.right: visButtons.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            CustomText {
                width: parent.width
                content: m.albumShown !== "" ? m.albumShown : (m.hasTrack ? m.title : "Nothing playing")
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                content: !m.hasTrack ? "Start something in any player"
                    : m.playing ? (m.remainingText !== "" ? m.remainingText + " left in this track" : "Playing")
                    : "Paused at " + m.elapsedText
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        Row {
            id: visButtons
            anchors.right: parent.right
            anchors.rightMargin: 21
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            ClusterButton {
                width: 48
                height: 48
                icon: root.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                iconSize: 20
                bg: root.loopState === MprisLoopState.None ? "transparent" : Colors.surfaceContainerHighest
                fg: root.loopState === MprisLoopState.None ? Colors.surfaceVariantText : Colors.primary
                enabled: root.canLoop
                onClicked: root.nextLoop()
            }
            ClusterButton {
                width: 48
                height: 48
                icon: "swap_horiz"
                iconSize: 20
                bg: "transparent"
                fg: Colors.surfaceVariantText
                opacity: root.playerCount > 1 ? 1 : 0
                enabled: root.playerCount > 1
                onClicked: root.nextPlayer()
            }
        }
    }

    component ClusterButton: Rectangle {
        id: cb
        property string icon: ""
        property real iconSize: 22
        property color bg: Colors.surfaceContainerHighest
        property color fg: Colors.surfaceText
        signal clicked

        radius: height / 2
        color: cbArea.containsMouse && cb.enabled ? Qt.lighter(cb.bg.a > 0 ? cb.bg : Colors.surfaceContainerHigh, 1.12) : cb.bg
        Behavior on color { EffectsColorAnim { speed: "fast" } }
        Behavior on radius { SpatialAnim {} }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: cb.icon
            iconSize: cbArea.pressed ? cb.iconSize - 2 : cb.iconSize
            fill: 1
            customColor: cb.fg
            opacity: cb.enabled ? 1 : 0.45
            Behavior on iconSize { SpatialAnim { speed: "fast" } }
        }

        MouseArea {
            id: cbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: cb.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: cb.clicked()
        }
    }
}
