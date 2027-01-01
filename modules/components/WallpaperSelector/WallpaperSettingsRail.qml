import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.platform
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property string tab: "colour"


    function nearest(vals, cur) {
        let best = 0
        for (let i = 1; i < vals.length; i++)
            if (Math.abs(vals[i] - cur) < Math.abs(vals[best] - cur))
                best = i
        return best
    }

    function setTheme(patch) {
        SettingsConfig.theme = Object.assign({}, SettingsConfig.theme, patch)
    }


    component SettingCard: CustomCard {
        id: sc
        property string title: ""
        property string sub: ""
        property Component trailing: null
        property bool locked: false
        autoRadius: false
        topRadius: 5
        bottomRadius: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            enabled: !sc.locked
            opacity: sc.locked ? 0.38 : 1

            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                CustomText {
                    Layout.fillWidth: true
                    content: sc.title
                    size: 13
                }

                CustomText {
                    Layout.fillWidth: true
                    visible: sc.sub !== ""
                    content: sc.sub
                    size: 11
                    weight: 400
                    customColor: Colors.outline
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }

            Loader {
                active: sc.trailing !== null
                visible: active
                sourceComponent: sc.trailing
            }
        }
    }

    component SliderCard: CustomCard {
        id: slc
        property string title: ""
        property int stepCount: 0
        property var stepLabels: []
        property int currentStep: -1
        signal stepPicked(int step)
        autoRadius: false
        topRadius: 5
        bottomRadius: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            CustomText {
                Layout.preferredWidth: 96
                content: slc.title
                size: 13
            }

            M3Slider {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                stepCount: slc.stepCount
                stepLabels: slc.stepLabels
                currentStep: slc.currentStep
                onStepChanged: step => slc.stepPicked(step)
            }
        }
    }

    FolderDialog {
        id: folderPicker
        title: "Select wallpaper directory"
        onAccepted: {
            const path = Paths.fromUrl(folder)
            SettingsConfig.general = Object.assign({}, SettingsConfig.general, { wallpaperDir: path })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        M3ButtonGroup {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            fillWidth: true
            iconSize: 15
            textSize: 11
            model: [
                { value: "colour",   label: "Colour",   icon: "palette" },
                { value: "source",   label: "Source",   icon: "folder" },
                { value: "video",    label: "Video",    icon: "movie" }
            ]
            activeCheck: v => root.tab === v
            onSegmentClicked: v => root.tab = v
        }

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: pages.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: CustomScrollBar {}

            Item {
                id: pages
                width: flick.width
                implicitHeight: {
                    switch (root.tab) {
                    case "source":   return sourcePage.implicitHeight
                    case "video":    return videoPage.implicitHeight
                    }
                    return colourPage.implicitHeight
                }

                ColumnLayout {
                    id: colourPage
                    width: parent.width
                    visible: root.tab === "colour"
                    spacing: 3

                    SettingCard {
                        topRadius: 20
                        title: "Current palette"
                        sub: (SettingsConfig.theme.matugenScheme ?? "scheme-content") + " · "
                             + (SettingsConfig.theme.matugenTheme ?? "dark")

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [Colors.primary, Colors.secondary, Colors.tertiary,
                                        Colors.primaryContainer, Colors.secondaryContainer,
                                        Colors.tertiaryContainer]

                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    topLeftRadius: index === 0 ? 14 : 6
                                    bottomLeftRadius: index === 0 ? 14 : 6
                                    topRightRadius: index === 5 ? 14 : 6
                                    bottomRightRadius: index === 5 ? 14 : 6
                                    color: modelData
                                    Behavior on color { EffectsColorAnim {} }
                                }
                            }
                        }
                    }

                    SettingCard {
                        title: "Theme mode"
                        trailing: M3ButtonGroup {
                            model: Settings.themeModes.map(m => ({ value: m.name.toLowerCase(), label: m.name, icon: m.icon }))
                            activeCheck: v => SettingsConfig.theme.matugenTheme === v
                            onSegmentClicked: v => ServiceWallpaper.flipMode(v)
                        }
                    }

                    SettingCard {
                        title: "Colour scheme"
                        sub: "How colours are pulled from the wallpaper"

                        CustomListNew {
                            Layout.fillWidth: true
                            expandsInline: true
                            fieldHeight: 30
                            color: Colors.surfaceContainerHighest
                            list: Settings.matugen
                            currentVal: SettingsConfig.theme.matugenScheme
                            onListChildClicked: child => {
                                const currentVal = child.name
                                if (currentVal && currentVal !== SettingsConfig.theme.matugenScheme) {
                                    root.setTheme({ matugenScheme: currentVal })
                                    ServiceWallpaper.reapply()
                                }
                            }
                        }
                    }

                    SettingCard {
                        bottomRadius: 5
                        title: "Transition"
                        sub: "Animation when the wallpaper changes"

                        CustomListNew {
                            Layout.fillWidth: true
                            expandsInline: true
                            fieldHeight: 30
                            color: Colors.surfaceContainerHighest
                            list: Settings.transitionTypes
                            currentVal: Settings.transitionOrDefault(SettingsConfig.theme.transitionType)
                            onListChildClicked: child => {
                                const currentVal = child.name
                                if (currentVal && currentVal !== SettingsConfig.theme.transitionType)
                                    root.setTheme({ transitionType: currentVal })
                            }
                        }
                    }

                    SettingCard {
                        bottomRadius: 5
                        title: "Workspace glide"
                        sub: SettingsConfig.general.wallpaperFill === "full" && !ServiceVideoWall.wanted
                            ? "Off while the whole wallpaper is shown"
                            : "The wallpaper slides a little when you switch workspace"
                        trailing: CustomToogle {
                            isToggleOn: SettingsConfig.general.wallpaperGlide ?? true
                            onToggled: state => {
                                SettingsConfig.general = Object.assign({}, SettingsConfig.general, { wallpaperGlide: state })
                            }
                        }
                    }

                    SettingCard {
                        bottomRadius: 5
                        title: "Depth camera"
                        locked: ServiceVideoWall.wanted
                        sub: ServiceVideoWall.wanted ? "Not used while a video plays"
                            : "The wallpaper moves in 3D when a panel or Settings opens"
                        trailing: CustomToogle {
                            isToggleOn: SettingsConfig.general.wallpaperCamera ?? true
                            onToggled: state => {
                                SettingsConfig.general = Object.assign({}, SettingsConfig.general, { wallpaperCamera: state })
                            }
                        }
                    }

                    SettingCard {
                        bottomRadius: 20
                        title: "Fit"
                        locked: ServiceVideoWall.wanted
                        sub: ServiceVideoWall.wanted ? "Not used while a video plays: videos always cover the screen"
                            : "Crop covers, Fill stretches, Full shows the whole image"
                        trailing: M3ButtonGroup {
                            model: Settings.wallpaperFills
                            activeCheck: v => Settings.wallpaperFillOrDefault(SettingsConfig.general.wallpaperFill) === v
                            onSegmentClicked: v => {
                                SettingsConfig.general = Object.assign({}, SettingsConfig.general, { wallpaperFill: v })
                            }
                        }
                    }
                }

                ColumnLayout {
                    id: videoPage
                    width: parent.width
                    visible: root.tab === "video"
                    spacing: 3

                    readonly property var vw: ServiceVideoWall
                    readonly property string status: {
                        const v = videoPage.vw
                        if (!v.sourceIsVideo) return "The wallpaper is an image. Pick one from Videos to play it"
                        if (Plugins.building === "video") return "Building the video player · " + Plugins.elapsed + " s"
                        if (!v.built) return (Plugins.errors.video ?? "") !== "" ? "The video player didn't build. See Settings, Video wallpaper"
                            : "The video player isn't built yet, so videos show as a still frame"
                        if (v.errorText !== "") return v.errorText
                        if (!v.enabled) return "Showing the still frame"
                        if (v.engineState === "playing") return v.converting ? "Playing · converting in the background" : "Playing"
                        if (v.engineState === "asleep") return (v.pauseReason || "Paused") + " · memory freed"
                        if (v.engineState === "paused") return v.pauseReason || "Paused"
                        return "Starting…"
                    }
                    function patch(p) {
                        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
                    }

                    SettingCard {
                        topRadius: 20
                        title: videoPage.vw.sourceIsVideo ? videoPage.vw.source.split("/").pop() : "No video in use"
                        sub: videoPage.status
                        trailing: videoPage.vw.built ? playButton : buildButton

                        Component {
                            id: playButton
                            M3IconButton {
                                visible: videoPage.vw.sourceIsVideo
                                implicitWidth: 40
                                implicitHeight: 40
                                icon: videoPage.vw.enabled && videoPage.vw.playing ? "pause" : "play_arrow"
                                onClicked: videoPage.vw.togglePlay()
                            }
                        }

                        Component {
                            id: buildButton
                            M3Button {
                                enabledButton: Plugins.building === ""
                                icon: "construction"
                                label: "Build"
                                onClicked: Plugins.build("video")
                            }
                        }
                    }

                    SettingCard {
                        title: "Play video"
                        locked: !videoPage.vw.built
                        sub: "Off shows the still frame, which also sets your colours"
                        trailing: CustomToogle {
                            isToggleOn: videoPage.vw.enabled && videoPage.vw.built
                            onToggled: state => videoPage.patch({ videoWallpaper: state })
                        }
                    }

                    SettingCard {
                        title: "Pause when"
                        sub: "Always paused while locked and in game mode"

                        CustomListNew {
                            id: pauseList
                            Layout.fillWidth: true
                            expandsInline: true
                            fieldHeight: 30
                            color: Colors.surfaceContainerHighest
                            readonly property var opts: [
                                { name: "Never", value: "never" },
                                { name: "A window is fullscreen", value: "fullscreen" },
                                { name: "Any window is open", value: "windows" }
                            ]
                            list: pauseList.opts
                            currentVal: (pauseList.opts.find(o => o.value === videoPage.vw.pauseWhen) ?? pauseList.opts[1]).name
                            onListChildClicked: child => {
                                const o = pauseList.opts.find(o => o.name === child?.name)
                                if (o && o.value !== videoPage.vw.pauseWhen)
                                    videoPage.patch({ videoPauseWhen: o.value })
                            }
                        }
                    }

                    SettingCard {
                        title: "Pause on battery"
                        sub: "Plays again when you plug in"
                        trailing: CustomToogle {
                            isToggleOn: videoPage.vw.pauseOnBattery
                            onToggled: state => videoPage.patch({ videoPauseBattery: state })
                        }
                    }

                    SettingCard {
                        title: "Free memory after"
                        sub: "Seconds paused before the video memory is let go. 0 keeps it"
                        trailing: CustomSpinBox {
                            value: videoPage.vw.sleepAfter
                            min: 0
                            limit: 300
                            inc: 5
                            suffix: " s"
                            onValChanged: if (val !== videoPage.vw.sleepAfter) videoPage.patch({ videoSleepAfter: val })
                        }
                    }

                    SettingCard {
                        title: "Frame rate"
                        sub: "60 fps costs about 3.6% CPU, 30 about 2%"
                        trailing: M3ButtonGroup {
                            model: [{ value: 24, label: "24" }, { value: 30, label: "30" }, { value: 60, label: "60" }]
                            activeCheck: v => videoPage.vw.fps === v
                            onSegmentClicked: v => videoPage.patch({ videoFps: v })
                        }
                    }

                    SettingCard {
                        title: "Resolution"
                        sub: "720p halves the video memory"
                        trailing: M3ButtonGroup {
                            model: [{ value: "screen", label: "Screen" }, { value: "720", label: "720p" }]
                            activeCheck: v => videoPage.vw.resolution === v
                            onSegmentClicked: v => videoPage.patch({ videoResolution: v })
                        }
                    }

                    SettingCard {
                        title: "Speed"
                        trailing: M3ButtonGroup {
                            model: [{ value: 0.5, label: "0.5×" }, { value: 0.75, label: "0.75×" }, { value: 1, label: "1×" }]
                            activeCheck: v => videoPage.vw.speed === v
                            onSegmentClicked: v => videoPage.patch({ videoSpeed: v })
                        }
                    }

                    SettingCard {
                        bottomRadius: 20
                        title: "Convert videos"
                        sub: "Re-encode once on the GPU to the frame rate and size above, so resuming is fast"
                        trailing: CustomToogle {
                            isToggleOn: videoPage.vw.convert
                            onToggled: state => videoPage.patch({ videoConvert: state })
                        }
                    }
                }

                ColumnLayout {
                    id: sourcePage
                    width: parent.width
                    visible: root.tab === "source"
                    spacing: 3

                    SettingCard {
                        topRadius: 20
                        title: "Folder"
                        sub: ServiceWallpaper.cacheModel.count + " wallpapers"

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Rectangle {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                Layout.fillWidth: true
                                implicitHeight: 32
                                topLeftRadius: 16
                                bottomLeftRadius: 16
                                topRightRadius: 6
                                bottomRightRadius: 6
                                color: Colors.surfaceContainerHighest
                                clip: true

                                CustomText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    content: ServiceWallpaper.wallpaperDir
                                    size: 11
                                    elide: Text.ElideLeft
                                }
                            }

                            M3IconButton {
                                implicitHeight: 32
                                implicitWidth: 40
                                topLeftRadius: 6
                                bottomLeftRadius: 6
                                topRightRadius: 16
                                bottomRightRadius: 16
                                icon: "folder_open"
                                iconSize: 18
                                onClicked: {
                                    GlobalStates.fileDialogOpen = true
                                    folderPicker.open()
                                }
                            }
                        }
                    }

                    SettingCard {
                        title: "Rescan folder"
                        sub: "Pick up wallpapers added outside the shell"
                        trailing: M3IconButton {
                            implicitHeight: 32
                            implicitWidth: 40
                            icon: "refresh"
                            iconSize: 18
                            onClicked: ServiceWallpaper.refresh()
                        }
                    }

                    SettingCard {
                        bottomRadius: 20
                        title: "Wallhaven API key"
                        sub: "Optional. Needed for adult content and faster searches"

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            Layout.fillWidth: true
                            implicitHeight: 32
                            radius: 16
                            color: Colors.surfaceContainerHighest

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 6

                                MaterialIconSymbol { content: "key"; iconSize: 16; customColor: Colors.outline }

                                TextInput {
                                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                    id: apiKeyInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    text: SettingsConfig.wallhaven.apiKey
                                    color: Colors.inverseSurface
                                    font.pixelSize: 13
                                    clip: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: TextInput.Password
                                    onEditingFinished: SettingsConfig.wallhaven = Object.assign({}, SettingsConfig.wallhaven, { apiKey: text })
                                }

                                MaterialIconSymbol {
                                    content: apiKeyInput.echoMode === TextInput.Password ? "visibility_off" : "visibility"
                                    iconSize: 16
                                    customColor: Colors.outline

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: apiKeyInput.echoMode = apiKeyInput.echoMode === TextInput.Password
                                                   ? TextInput.Normal : TextInput.Password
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
