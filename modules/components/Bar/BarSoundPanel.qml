import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property real maxHeight: 600
    readonly property bool holdOpen: false
    property bool micOpen: false

    readonly property string displayFamily: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property var streams: ServicePipewire.playbacks.filter(n => n && n.audio
        && (n.properties?.["media.class"] ?? "") === "Stream/Output/Audio")
    readonly property var otherSources: ServicePipewire.sources.filter(n => n && n !== ServicePipewire.source)
    readonly property var fxModel: ServiceSoundFx.styles.map(s => ({ value: s.value, icon: s.icon }))

    implicitWidth: 360
    implicitHeight: Math.min(root.maxHeight, headerRow.implicitHeight + frame.spacing + column.implicitHeight + 24)

    PwNodePeakMonitor { id: inputPeak; node: ServicePipewire.source }

    function kindOf(node) {
        const n = String(node?.name ?? "").toLowerCase()
        if (n.indexOf("bluez") >= 0)
            return { icon: "headphones", sub: "Bluetooth" }
        if (n.indexOf("hdmi") >= 0 || n.indexOf("displayport") >= 0)
            return { icon: "tv", sub: "HDMI" }
        if (n.indexOf("usb") >= 0)
            return { icon: "usb", sub: "USB audio" }
        return { icon: "speaker", sub: "Built-in audio" }
    }

    function pct(v) {
        return Math.round(Math.max(0, v) * 100)
    }

    function micStatus() {
        const apps = ServicePipewire.micApps
        const who = ServicePipewire.micMuted ? "Muted"
            : apps.length === 1 ? apps[0] + " is listening"
            : apps.length > 1 ? apps.length + " apps are listening"
            : "Not in use"
        return who + ", " + root.pct(ServicePipewire.micVolume) + "%"
    }

    function appOf(node) {
        return node?.properties?.["application.name"] || node?.name || "Unknown"
    }

    function mediaOf(node) {
        const m = String(node?.properties?.["media.name"] ?? "")
        return m === root.appOf(node) || /^(playback|audio ?stream|output|stream|audio)$/i.test(m) ? "" : m
    }

    function toggleStream(node) {
        if (node?.audio)
            node.audio.muted = !node.audio.muted
    }

    function pickFx(value) {
        if (ServiceSoundFx.enabled && ServiceSoundFx.style === value)
            ServiceSoundFx.set({ soundFxOn: false })
        else
            ServiceSoundFx.set({ soundFxOn: true, soundFxStyle: value })
    }

    component SectionLabel: CustomText {
        Layout.topMargin: 6
        Layout.leftMargin: 4
        Layout.bottomMargin: 2
        size: 12
        weight: 500
        customColor: Colors.surfaceVariantText
    }

    ColumnLayout {
        id: frame
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            Layout.leftMargin: 4
            spacing: 10

            CustomText {
                Layout.fillWidth: true
                content: "Sound"
                family: root.displayFamily
                size: 22
                renderType: Text.QtRendering
            }

            HeroTag { key: "volume"; item: volHero; target: true }

            M3IconButton {
                id: volHero
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                icon: ServicePipewire.muted ? "volume_off" : "volume_up"
                iconSize: 20
                square: ServicePipewire.muted
                iconColor: ServicePipewire.muted ? Colors.error : Colors.surfaceVariantText
                tip: ServicePipewire.muted ? "Unmute" : "Mute"
                onClicked: ServicePipewire.toggleMute()
            }

            M3IconButton {
                id: soundGear
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                icon: "settings"
                iconSize: 20
                tip: "Sound settings"
                onClicked: GlobalStates.openQuickSettings(1, soundGear)
            }
        }

        SmoothFlickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: column.implicitHeight
            interactive: contentHeight > height
            ScrollBar.vertical: CustomScrollBar {}

            ColumnLayout {
                id: column
                width: parent.width
                spacing: 6

                SectionLabel { content: "Output" }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        id: outRep
                        model: ServicePipewire.sinks

                        delegate: Rectangle {
                            id: dev
                            required property var modelData
                            required property int index
                            readonly property bool sel: dev.modelData === ServicePipewire.sink
                            readonly property var kind: root.kindOf(dev.modelData)
                            readonly property real topR: dev.index === 0 ? 24 : 6
                            readonly property real botR: dev.index === outRep.count - 1 ? 24 : 6
                            readonly property color ink: dev.sel ? Colors.primaryContainerText : Colors.surfaceText

                            Layout.fillWidth: true
                            implicitHeight: dev.sel ? devCol.implicitHeight + 24 : 64
                            Behavior on implicitHeight { SpatialAnim {} }
                            clip: true
                            HeroTag { key: dev.sel ? "pour" : "-"; item: dev; target: true }
                            property bool poured: false
                            color: dev.poured ? Qt.alpha(Colors.primaryContainer, 0) : dev.sel ? Colors.primaryContainer
                                 : devArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                            topLeftRadius: dev.topR
                            topRightRadius: dev.topR
                            bottomLeftRadius: dev.botR
                            bottomRightRadius: dev.botR
                            Behavior on color { enabled: !dev.poured; EffectsColorAnim {} }

                            CustomMouseArea {
                                id: devArea
                                enabled: !dev.sel
                                hoverEnabled: true
                                topLeftRadius: dev.topR
                                topRightRadius: dev.topR
                                bottomLeftRadius: dev.botR
                                bottomRightRadius: dev.botR
                                onClicked: ServicePipewire.setAudioSink(dev.modelData)
                            }

                            ColumnLayout {
                                id: devCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        radius: 20
                                        color: dev.sel ? Colors.primaryContainerText : Colors.surfaceContainerHighest
                                        Behavior on color { EffectsColorAnim {} }

                                        MaterialIconSymbol {
                                            anchors.centerIn: parent
                                            content: dev.kind.icon
                                            iconSize: 22
                                            fill: 1
                                            customColor: dev.sel ? Colors.primaryContainer : Colors.surfaceVariantText
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: dev.modelData?.description ?? dev.modelData?.name ?? "Output"
                                            size: 14
                                            weight: dev.sel ? 600 : 500
                                            customColor: dev.ink
                                            elide: Text.ElideRight
                                        }

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: dev.sel ? dev.kind.sub + (ServicePipewire.muted ? ", muted" : ", in use") : dev.kind.sub
                                            size: 12
                                            customColor: dev.sel ? Qt.alpha(Colors.primaryContainerText, 0.8) : Colors.surfaceVariantText
                                            elide: Text.ElideRight
                                        }
                                    }

                                    HeroTag { key: dev.sel ? "percent" : "-"; item: devPct; target: true; textMorph: true }
                                    CustomText {
                                        id: devPct
                                        Layout.preferredWidth: dev.sel ? implicitWidth : 0
                                        Behavior on Layout.preferredWidth { SpatialAnim {} }
                                        opacity: dev.sel ? 1 : 0
                                        Behavior on opacity { EffectsAnim {} }
                                        content: ServicePipewire.muted ? "Off" : root.pct(ServicePipewire.volume)
                                        family: root.displayFamily
                                        size: 26
                                        renderType: Text.QtRendering
                                        customColor: Colors.primaryContainerText
                                    }
                                }

                                ExpressiveSlider {
                                    interactive: dev.sel
                                    opacity: dev.sel ? 1 : 0
                                    Behavior on opacity { EffectsAnim {} }
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    value: ServicePipewire.volume
                                    muted: ServicePipewire.muted
                                    glyph: ServicePipewire.muted ? "volume_off"
                                         : ServicePipewire.volume > 0.6 ? "volume_up"
                                         : ServicePipewire.volume > 0.2 ? "volume_down" : "volume_mute"
                                    accent: Colors.primaryContainerText
                                    onAccent: Colors.primaryContainer
                                    track: Qt.alpha(Colors.primaryContainerText, 0.22)
                                    onTrack: Colors.primaryContainerText
                                    onMoved: v => ServicePipewire.setVolume(v)
                                }

                                RowLayout {
                                    visible: !Features.missingTool("soundFx")
                                    enabled: dev.sel
                                    opacity: dev.sel ? 1 : 0
                                    Behavior on opacity { EffectsAnim {} }
                                    Layout.fillWidth: true
                                    spacing: 8

                                    CustomText {
                                        Layout.preferredWidth: 84
                                        content: ServiceSoundFx.error !== "" ? "Effects failed"
                                               : ServiceSoundFx.enabled ? ServiceSoundFx.styleLabel : "Effects off"
                                        size: 12
                                        weight: 600
                                        customColor: Colors.primaryContainerText
                                        elide: Text.ElideRight
                                    }

                                    M3ButtonGroup {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        fillWidth: true
                                        iconSize: 18
                                        model: root.fxModel
                                        activeCheck: v => ServiceSoundFx.enabled && ServiceSoundFx.style === v
                                        activeColor: Colors.primaryContainerText
                                        activeTextColor: Colors.primaryContainer
                                        inactiveColor: Qt.alpha(Colors.primaryContainerText, 0.16)
                                        inactiveTextColor: Colors.primaryContainerText
                                        onSegmentClicked: v => root.pickFx(v)
                                    }
                                }
                            }
                        }
                    }
                }

                SectionLabel { content: "Microphone" }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Rectangle {
                        id: micCard
                        readonly property real botR: root.micOpen && root.otherSources.length > 0 ? 6 : 24
                        Layout.fillWidth: true
                        implicitHeight: root.micOpen ? micCol.implicitHeight + 20 : 60
                        Behavior on implicitHeight { SpatialAnim {} }
                        clip: true
                        color: micArea.containsMouse && !root.micOpen ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                        topLeftRadius: 24
                        topRightRadius: 24
                        bottomLeftRadius: micCard.botR
                        bottomRightRadius: micCard.botR
                        Behavior on bottomLeftRadius { SpatialAnim { speed: "fast" } }
                        Behavior on bottomRightRadius { SpatialAnim { speed: "fast" } }
                        Behavior on color { EffectsColorAnim {} }

                        CustomMouseArea {
                            id: micArea
                            hoverEnabled: true
                            topLeftRadius: 24
                            topRightRadius: 24
                            bottomLeftRadius: micCard.botR
                            bottomRightRadius: micCard.botR
                            onClicked: root.micOpen = !root.micOpen
                        }

                        ColumnLayout {
                            id: micCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 14; topMargin: 10 }
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                M3IconButton {
                                    readonly property color ink: ServicePipewire.micMuted ? Colors.errorContainerText : Colors.tertiaryText
                                    icon: ServicePipewire.micMuted ? "mic_off" : "mic"
                                    iconSize: 22
                                    iconFill: 1
                                    square: ServicePipewire.micMuted
                                    readonly property color base: ServicePipewire.micMuted ? Colors.errorContainer : Colors.tertiary
                                    color: micHover.hovered ? Qt.tint(base, Qt.alpha(ink, 0.08)) : base
                                    iconColor: ink
                                    iconHoverColor: ink
                                    tip: ServicePipewire.micMuted ? "Unmute microphone" : "Mute microphone"
                                    onClicked: ServicePipewire.toggleMicMute()

                                    HoverHandler { id: micHover }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    CustomText {
                                        Layout.fillWidth: true
                                        content: ServicePipewire.source?.description ?? "No microphone"
                                        size: 14
                                        weight: 500
                                        elide: Text.ElideRight
                                    }

                                    CustomText {
                                        Layout.fillWidth: true
                                        content: root.micStatus()
                                        size: 12
                                        customColor: ServicePipewire.micMuted ? Colors.error : Colors.surfaceVariantText
                                        elide: Text.ElideRight
                                    }
                                }

                                MeterSplitTrack {
                                    Layout.preferredWidth: 52
                                    Layout.preferredHeight: 8
                                    value: ServicePipewire.micMuted ? 0 : Math.min(1, inputPeak.peak * 1.6)
                                    stopDot: false
                                    color: Colors.tertiary
                                    trackColor: Colors.surfaceContainerHighest
                                }
                            }

                            ExpressiveSlider {
                                interactive: root.micOpen
                                opacity: root.micOpen ? 1 : 0
                                Behavior on opacity { EffectsAnim {} }
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                Layout.bottomMargin: 2
                                value: ServicePipewire.micVolume
                                muted: ServicePipewire.micMuted
                                glyph: ServicePipewire.micMuted ? "mic_off" : "mic"
                                accent: Colors.tertiary
                                onAccent: Colors.tertiaryText
                                onMoved: v => ServicePipewire.setMicVolume(v)
                            }
                        }
                    }

                    Repeater {
                        model: root.otherSources

                        delegate: Rectangle {
                            id: src
                            required property var modelData
                            required property int index
                            readonly property real botR: src.index === root.otherSources.length - 1 ? 24 : 6
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.micOpen ? 52 : 0
                            Behavior on Layout.preferredHeight { SpatialAnim {} }
                            visible: Layout.preferredHeight > 0.5
                            opacity: root.micOpen ? 1 : 0
                            Behavior on opacity { EffectsAnim {} }
                            clip: true
                            color: srcArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                            topLeftRadius: 6
                            topRightRadius: 6
                            bottomLeftRadius: src.botR
                            bottomRightRadius: src.botR
                            Behavior on color { EffectsColorAnim {} }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 20
                                anchors.rightMargin: 14
                                spacing: 20

                                MaterialIconSymbol {
                                    content: "mic_external_on"
                                    iconSize: 20
                                    customColor: Colors.surfaceVariantText
                                }

                                CustomText {
                                    Layout.fillWidth: true
                                    content: src.modelData?.description ?? src.modelData?.name ?? "Input"
                                    size: 13
                                    weight: 500
                                    elide: Text.ElideRight
                                }
                            }

                            CustomMouseArea {
                                id: srcArea
                                hoverEnabled: true
                                topLeftRadius: 6
                                topRightRadius: 6
                                bottomLeftRadius: src.botR
                                bottomRightRadius: src.botR
                                onClicked: ServicePipewire.setAudioSource(src.modelData)
                            }
                        }
                    }
                }

                SectionLabel { content: "Playing now" }

                CustomCard {
                    visible: root.streams.length === 0
                    autoRadius: false
                    topRadius: 24
                    bottomRadius: 24
                    color: Colors.surfaceContainerLow

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        MaterialIconSymbol { content: "music_off"; iconSize: 18; customColor: Colors.outline }
                        CustomText { content: "Nothing is playing"; size: 12; customColor: Colors.outline }
                    }
                }

                ColumnLayout {
                    visible: root.streams.length > 0 && root.streams.length <= 2
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        model: root.streams.length <= 2 ? root.streams : []

                        delegate: Rectangle {
                            id: app
                            required property var modelData
                            required property int index
                            readonly property real vol: app.modelData.audio?.volume ?? 0
                            readonly property bool muted: !!app.modelData.audio?.muted
                            readonly property string media: root.mediaOf(app.modelData)
                            readonly property real topR: app.index === 0 ? 24 : 6
                            readonly property real botR: app.index === root.streams.length - 1 ? 24 : 6

                            Layout.fillWidth: true
                            implicitHeight: appCol.implicitHeight + 24
                            color: Colors.surfaceContainerLow
                            topLeftRadius: app.topR
                            topRightRadius: app.topR
                            bottomLeftRadius: app.botR
                            bottomRightRadius: app.botR

                            ColumnLayout {
                                id: appCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 14; topMargin: 12 }
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        radius: app.muted ? 12 : 20
                                        color: appIconArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                                        Behavior on radius { SpatialAnim { speed: "fast" } }
                                        Behavior on color { EffectsColorAnim {} }

                                        Image {
                                            id: appIcon
                                            anchors.centerIn: parent
                                            width: 24
                                            height: 24
                                            source: IconUtil.getIconPath(app.modelData.name)
                                            sourceSize.width: 48
                                            sourceSize.height: 48
                                            fillMode: Image.PreserveAspectFit
                                            visible: status === Image.Ready && !app.muted
                                        }

                                        MaterialIconSymbol {
                                            anchors.centerIn: parent
                                            content: app.muted ? "volume_off" : "music_note"
                                            iconSize: 20
                                            customColor: app.muted ? Colors.error : Colors.surfaceVariantText
                                            visible: app.muted || appIcon.status !== Image.Ready
                                        }

                                        CustomMouseArea {
                                            id: appIconArea
                                            hoverEnabled: true
                                            radius: parent.radius
                                            onClicked: root.toggleStream(app.modelData)
                                        }

                                        CustomToolTip {
                                            content: app.muted ? "Unmute" : "Mute"
                                            visible: appIconArea.containsMouse
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 2

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: root.appOf(app.modelData)
                                            size: 14
                                            weight: 500
                                            elide: Text.ElideRight
                                        }

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: app.muted ? "Muted" : app.media !== "" ? app.media : "Playing"
                                            size: 12
                                            customColor: app.muted ? Colors.error : Colors.surfaceVariantText
                                            elide: Text.ElideRight
                                        }
                                    }

                                    CustomText {
                                        content: root.pct(app.vol) + "%"
                                        size: 14
                                        weight: 600
                                        customColor: Colors.surfaceVariantText
                                    }
                                }

                                ExpressiveSlider {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    value: app.vol
                                    muted: app.muted
                                    glyph: app.muted ? "volume_off" : app.vol > 0.6 ? "volume_up" : app.vol > 0.2 ? "volume_down" : "volume_mute"
                                    onMoved: v => ServicePipewire.setSinkVolume(app.modelData, v)
                                }
                            }
                        }
                    }
                }

                CustomCard {
                    visible: root.streams.length > 2
                    autoRadius: false
                    topRadius: 24
                    bottomRadius: 24
                    color: Colors.surfaceContainerLow

                    Grid {
                        id: dials
                        readonly property int cols: Math.max(1, Math.min(4, root.streams.length))
                        readonly property real cellW: (width - (dials.cols - 1) * dials.columnSpacing) / dials.cols
                        Layout.fillWidth: true
                        columns: dials.cols
                        columnSpacing: 0
                        rowSpacing: 12

                        Repeater {
                            model: root.streams.length > 2 ? root.streams : []

                            delegate: Item {
                                id: dial
                                required property var modelData
                                readonly property string appName: root.appOf(dial.modelData)
                                readonly property string mediaName: root.mediaOf(dial.modelData)
                                readonly property real vol: dial.modelData.audio?.volume ?? 0
                                readonly property bool muted: !!dial.modelData.audio?.muted

                                function setVol(v) {
                                    ServicePipewire.setSinkVolume(dial.modelData, Math.max(0, Math.min(1, v)))
                                }

                                width: dials.cellW
                                height: dialCol.implicitHeight

                                ColumnLayout {
                                    id: dialCol
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 8
                                    spacing: 4

                                    Item {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 72
                                        Layout.preferredHeight: 72

                                        CustomCircularProgressBar {
                                            anchors.fill: parent
                                            thickness: 6
                                            showText: false
                                            progress: dial.vol
                                            baseColor: Colors.surfaceContainerHighest
                                            lineColor: dial.muted ? Colors.outlineVariant : Colors.primary
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 44
                                            height: 44
                                            radius: 22
                                            color: dialArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                                            Behavior on color { EffectsColorAnim {} }

                                            Image {
                                                id: dialIcon
                                                anchors.centerIn: parent
                                                width: 26
                                                height: 26
                                                source: IconUtil.getIconPath(dial.modelData.name)
                                                sourceSize.width: 52
                                                sourceSize.height: 52
                                                fillMode: Image.PreserveAspectFit
                                                visible: status === Image.Ready && !dial.muted
                                            }

                                            MaterialIconSymbol {
                                                anchors.centerIn: parent
                                                content: dial.muted ? "volume_off" : "music_note"
                                                iconSize: 20
                                                customColor: dial.muted ? Colors.error : Colors.surfaceVariantText
                                                visible: dial.muted || dialIcon.status !== Image.Ready
                                            }
                                        }

                                        MouseArea {
                                            id: dialArea
                                            property real pressY: 0
                                            property real startVol: 0
                                            property bool dragging: false
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: dialArea.dragging ? Qt.SizeVerCursor : Qt.PointingHandCursor
                                            preventStealing: true
                                            onPressed: event => {
                                                dialArea.pressY = event.y
                                                dialArea.startVol = dial.vol
                                                dialArea.dragging = false
                                            }
                                            onPositionChanged: event => {
                                                if (!dialArea.pressed)
                                                    return
                                                const d = dialArea.pressY - event.y
                                                if (!dialArea.dragging && Math.abs(d) < 4)
                                                    return
                                                dialArea.dragging = true
                                                dial.setVol(dialArea.startVol + d / 120)
                                            }
                                            onReleased: {
                                                if (!dialArea.dragging)
                                                    root.toggleStream(dial.modelData)
                                                dialArea.dragging = false
                                            }
                                            onWheel: wheel => dial.setVol(dial.vol + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                                        }

                                        CustomToolTip {
                                            content: (dial.mediaName !== "" ? dial.mediaName + "\n" : "")
                                                     + "Click to " + (dial.muted ? "unmute" : "mute") + ", drag or scroll for volume"
                                            visible: dialArea.containsMouse && !dialArea.pressed
                                        }
                                    }

                                    CustomText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        content: dial.appName
                                        size: 13
                                        weight: 500
                                        elide: Text.ElideRight
                                    }

                                    CustomText {
                                        Layout.fillWidth: true
                                        Layout.topMargin: -3
                                        horizontalAlignment: Text.AlignHCenter
                                        content: dial.muted ? "Muted" : root.pct(dial.vol) + "%"
                                        size: 11
                                        customColor: dial.muted ? Colors.error : Colors.surfaceVariantText
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
