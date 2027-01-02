import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import Qt.labs.platform
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.WallpaperSelector
import qs.modules.components.LockScreen

Item {
    id: root
    anchors.fill: parent

    readonly property var theme: SettingsConfig.theme ?? ({})
    readonly property string scheme: root.theme.matugenScheme ?? "scheme-content"
    readonly property string schemeLabel: root.prettyScheme(root.scheme)
    readonly property var schemes: Settings.matugen.map(m => m.name).filter(n => n !== "scheme-kindle")
    readonly property bool presetOn: root.theme.colorSource === "preset"
    readonly property string presetName: ({ catppuccin: "Catppuccin", dracula: "Dracula", nord: "Nord", gruvbox: "Gruvbox",
        tokyonight: "Tokyo Night", rosepine: "Rosé Pine", everforest: "Everforest", kanagawa: "Kanagawa", onedark: "One",
        solarized: "Solarized" })[root.theme.preset ?? "catppuccin"] ?? "Catppuccin"
    readonly property string wallpaperDir: SettingsConfig.general.wallpaperDir ?? (Paths.home + "/wallpaper")
    readonly property string fill: Settings.wallpaperFillOrDefault(SettingsConfig.general.wallpaperFill)
    readonly property var appNames: ({
        kitty: "kitty", tmux: "tmux", starship: "Starship", btop: "btop", hyprland: "Hyprland borders",
        gtk3: "GTK 3", gtk4: "GTK 4", qt: "Qt", papirus: "Papirus folders", firefox: "Firefox and Zen",
        obsidian: "Obsidian", waybar: "Waybar", nwgdock: "nwg-dock"
    })
    property var themeApps: []
    readonly property var appGroups: [
        { id: "terminal", title: "Terminal and shell" },
        { id: "desktop", title: "Desktop" },
        { id: "apps", title: "Apps" }
    ]
    readonly property var appsPicked: {
        const ids = root.theme.themeApps
        if (Array.isArray(ids))
            return ids
        return root.themeApps.filter(a => a.installed).map(a => a.id)
    }

    function appOn(id) {
        return root.appsPicked.indexOf(id) >= 0
    }

    function setApp(id, on) {
        const order = root.themeApps.map(a => a.id)
        let next = root.appsPicked.filter(x => x !== id)
        if (on)
            next.push(id)
        next.sort((a, b) => order.indexOf(a) - order.indexOf(b))
        root.patchTheme({ themeApps: next })
        if (on) {
            applyAppProc.queue = applyAppProc.queue.concat([id])
            if (!applyAppProc.running)
                applyAppProc.next()
        }
    }

    Process {
        id: appsListProc
        command: [ServiceWallpaper.cli, "apps", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.themeApps = JSON.parse(text)
                } catch (e) {
                    root.themeApps = []
                }
            }
        }
    }

    Process {
        id: applyAppProc
        property var queue: []
        function next() {
            if (applyAppProc.queue.length === 0)
                return
            const ids = applyAppProc.queue.join(",")
            applyAppProc.queue = []
            applyAppProc.command = [ServiceWallpaper.cli, "scheme", "apply", "--apps", ids]
            applyAppProc.running = true
        }
        onExited: applyAppProc.next()
    }

    function prettyScheme(s) {
        const t = String(s).replace("scheme-", "").replace(/-/g, " ")
        return t.charAt(0).toUpperCase() + t.slice(1)
    }

    function patchTheme(p) {
        SettingsConfig.theme = Object.assign({}, SettingsConfig.theme, p)
    }

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    readonly property string videoStatus: {
        const v = ServiceVideoWall
        if (!v.sourceIsVideo)
            return "The wallpaper is an image"
        if (!v.built)
            return "Showing the still frame until the video player is built"
        if (v.errorText !== "")
            return v.errorText
        if (!v.enabled)
            return "Showing the still frame"
        if (v.engineState === "playing")
            return v.converting ? "Playing · converting in the background" : "Playing"
        if (v.engineState === "asleep")
            return (v.pauseReason || "Paused") + " · memory freed"
        if (v.engineState === "paused")
            return v.pauseReason || "Paused"
        return "Starting…"
    }
    readonly property string videoCost: {
        const v = ServiceVideoWall
        const ram = (v.resolution === "720" ? 30 : 32) + (v.fps === 60 ? 5 : 0)
        const cpu = v.fps === 60 ? 3.6 : v.fps === 24 ? 1.7 : 2.1
        return "about " + ram + " MB · " + cpu + "% CPU"
    }

    function setKindle(on) {
        if (on === KindleMode.active)
            return
        const t = SettingsConfig.theme
        root.patchTheme(on ? { matugenScheme: "scheme-kindle", kindlePrevScheme: t.matugenScheme }
                           : { matugenScheme: t.kindlePrevScheme ?? "scheme-content" })
        ServiceWallpaper.reapply()
    }


    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    FolderDialog {
        id: folderPicker
        title: "Select wallpaper directory"
        onAccepted: {
            root.patchGeneral({ wallpaperDir: Paths.fromUrl(folderPicker.folder) })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    Timer {
        id: kindleAnsiApply
        interval: 400
        onTriggered: ServiceWallpaper.applyTheme()
    }

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property string primary: root.general.primaryMonitor ?? ""
    readonly property var scales: [
        { value: "compact", label: "Compact" }, { value: "normal", label: "Normal" },
        { value: "large", label: "Large" }, { value: "xlarge", label: "X-Large" }
    ]
    readonly property var weights: [
        { value: "thin", label: "Thin" }, { value: "regular", label: "Regular" }, { value: "medium", label: "Medium" },
        { value: "semibold", label: "Semibold" }, { value: "bold", label: "Bold" }, { value: "extrabold", label: "Extrabold" }
    ]
    readonly property string fontWeight: root.general.fontWeight ?? "extrabold"

    function patch(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    function editBar() {
        GlobalStates.settingsOpen = false
        GlobalStates.openEdit("edges")
    }

    StageView {
        id: stages
        StagePage {
            stageId: "front"

            Item {
                id: preview
                Layout.fillWidth: true
                implicitHeight: 200

                readonly property string wpPath: Colors.wallpaper ?? ""
                readonly property bool hasWallpaper: wpPath.length > 0
                readonly property string wpName: hasWallpaper ? wpPath.substring(wpPath.lastIndexOf("/") + 1) : "No wallpaper"
                readonly property int wsCount: Math.max(1, Math.min(6, root.general.workspaceCount ?? 10))
                readonly property string greeting: LockSession.greeting

                ClippingRectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: desk
                    anchors.fill: parent
                    radius: 28
                    color: Colors.surfaceContainerHighest

                    Image {
                        anchors.fill: parent
                        visible: preview.hasWallpaper
                        source: !preview.hasWallpaper ? ""
                            : KindleMode.wallpaper !== "keep" && WallpaperTheme.wallpaperScreen !== "" ? WallpaperTheme.wallpaperScreen
                            : preview.wpPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(1360, 400)
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: !preview.hasWallpaper
                        content: "image"
                        iconSize: 32
                        customColor: Colors.outline
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        x: 12
                        y: 10
                        width: parent.width - 24
                        height: 30
                        radius: 15
                        color: Qt.alpha(Colors.surface, 0.9)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            MaterialIconSymbol { content: "apps"; iconSize: 15; fill: 1; customColor: Colors.primary }

                            Row {
                                spacing: 4
                                Repeater {
                                    model: preview.wsCount
                                    Rectangle {
                                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                        required property int index
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: index === 0 ? 18 : 8
                                        height: 8
                                        radius: 4
                                        color: index === 0 ? Colors.primary : index < 3 ? Colors.outline : Colors.outlineVariant
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            CustomText {
                                content: Qt.formatDateTime(clock.date, "ddd d MMM · hh:mm")
                                size: 11
                                weight: 500
                            }

                            Item { Layout.fillWidth: true }

                            MaterialIconSymbol { content: "lan"; iconSize: 14; fill: 1 }
                            MaterialIconSymbol { content: "volume_up"; iconSize: 14; fill: 1 }
                            MaterialIconSymbol { content: "battery_5_bar"; iconSize: 14; fill: 1 }
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: deskPanel
                        x: 14
                        y: parent.height - height - 14
                        width: 236
                        height: deskPanelCol.implicitHeight + 24
                        radius: 20
                        color: Qt.alpha(Colors.surfaceContainer, 0.93)

                        ColumnLayout {
                            id: deskPanelCol
                            x: 16
                            y: 12
                            width: parent.width - 32
                            spacing: 6

                            CustomText {
                                Layout.fillWidth: true
                                content: preview.greeting
                                family: root.general.displayFont ?? "Rubik"
                                renderType: Text.QtRendering
                                size: 22
                                elide: Text.ElideRight
                            }

                            CustomText {
                                Layout.fillWidth: true
                                content: (root.general.defaultFont ?? "Rubik") + " sets every label. " + (root.general.displayFont ?? "Titan One") + " sets the big titles and numbers."
                                size: 12
                                wrapMode: Text.WordWrap
                                customColor: Colors.outline
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 16
                        spacing: -8

                        Repeater {
                            model: 5

                            Rectangle {
                                required property int index
                                width: 30
                                height: 30
                                radius: 15
                                color: KindleMode.active ? ["#000000", "#555555", "#999999", "#dddddd", "#ffffff"][index]
                                    : [Colors.primary, Colors.secondary, Colors.tertiaryContainer, Colors.primaryContainer, Colors.surfaceContainerHighest][index]
                                border.width: 3
                                border.color: Colors.surface
                            }
                        }
                    }
                }
            }

            StageCard {
                icon: "palette"
                title: "Colours"
                subtitle: KindleMode.active ? "Kindle greys" : root.presetOn ? root.presetName + " theme" : "From your wallpaper"
                more: (KindleMode.active ? 0 : root.presetOn ? 2 : 1) + (root.themeApps.length || Object.keys(root.appNames).length)
                target: "colours"

                controls: CustomListNew {
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 32
                    color: Colors.surfaceContainerHighest
                    currentVal: (root.theme.matugenTheme ?? "dark") === "light" ? "Light" : "Dark"
                    list: [{ name: "Light", icon: "light_mode" }, { name: "Dark", icon: "dark_mode" }]
                    onListChildClicked: child => {
                        if (child)
                            ServiceWallpaper.flipMode(child.name.toLowerCase())
                    }
                }

                StageDropdownRow {
                    locked: KindleMode.active
                    title: "Theme"
                    subtitle: KindleMode.active ? "Kindle mode is on, so its greys win until you turn it off" : "Wallpaper colours, or a fixed palette"
                    options: presets.names
                    current: presets.currentName
                    onPicked: name => presets.pickName(name)
                }

                StageDropdownRow {
                    visible: !root.presetOn && !KindleMode.active
                    title: "Colour scheme"
                    subtitle: "How strongly the wallpaper colours show"
                    options: root.schemes.map(v => root.prettyScheme(v))
                    current: root.schemeLabel
                    onPicked: name => {
                        root.patchTheme({ matugenScheme: root.schemes.find(v => root.prettyScheme(v) === name) })
                        ServiceWallpaper.reapply()
                    }
                }

                ThemePresets {
                    id: presets
                    visible: false
                }
            }

            StageCard {
                icon: "wallpaper"
                title: "Wallpaper"
                subtitle: preview.wpName + (ServiceVideoWall.wanted ? " · video" : "")
                more: 5
                target: "wallpaper"

                StageDropdownRow {
                    title: "Transition"
                    subtitle: "Animation when the wallpaper changes"
                    options: Settings.transitionTypes
                    current: Settings.transitionOrDefault(root.theme.transitionType)
                    onPicked: name => root.patchTheme({ transitionType: name })
                }

                StageSwitchRow {
                    title: "Workspace glide"
                    subtitle: root.fill === "full" && !ServiceVideoWall.wanted ? "Off while the whole wallpaper is shown"
                        : "The wallpaper slides a little when you switch workspace"
                    checked: SettingsConfig.general.wallpaperGlide ?? true
                    onToggled: on => root.patchGeneral({ wallpaperGlide: on })
                }
            }

            StageCard {
                icon: "toolbar"
                title: "Bar and workspaces"
                subtitle: root.primary === "" ? "Full bar on every screen" : "Full bar on " + root.primary

                controls: M3Button {
                    variant: "tonal"
                    icon: "edit"
                    label: "Edit the bar"
                    onClicked: root.editBar()
                }

                StageChoiceRow {
                    title: "Main screen"
                    subtitle: root.primary === "" ? "Every screen shows the full bar" : "The others show a minimal one"
                    options: [{ value: "", label: "All" }].concat(ServiceDisplay.monitorList.map(m => ({ value: m.name, label: m.name })))
                        .concat(root.primary !== "" && !ServiceDisplay.monitorList.some(m => m.name === root.primary) ? [{ value: root.primary, label: root.primary }] : [])
                    current: root.primary
                    onPicked: v => root.patch({ primaryMonitor: v })
                }

                StageLevelRow {
                    title: "Workspace count"
                    subtitle: "How many the bar shows"
                    from: 1
                    to: 20
                    step: 1
                    current: root.general.workspaceCount ?? 10
                    onCommitted: v => root.patch({ workspaceCount: Math.round(v) })
                }

                StageSwitchRow {
                    title: "Show workspace numbers"
                    subtitle: "In the Pill style and on the small bar of other screens"
                    checked: root.general.showWorkspaceNumbers ?? false
                    onToggled: on => root.patch({ showWorkspaceNumbers: on })
                }

                StageSwitchRow {
                    title: "Each screen has its own"
                    subtitle: "A monitor shows only its own workspaces"
                    checked: root.general.perMonitorWorkspaces ?? false
                    onToggled: on => root.patch({ perMonitorWorkspaces: on })
                }
            }

            StageGap { slim: true }

            StageChoiceRow {
                icon: "animation"
                title: "Animation speed"
                subtitle: (root.general.motionSpeed ?? "normal") === "off" ? "Everything jumps straight to its end state"
                    : (root.general.motionScheme ?? "expressive") === "standard" ? "Standard style" : "Expressive style"
                options: [
                    { value: "relaxed", label: "Relaxed" },
                    { value: "normal", label: "Normal" },
                    { value: "quick", label: "Quick" },
                    { value: "off", label: "Off" }
                ]
                current: root.general.motionSpeed ?? "normal"
                target: "motion"
                onPicked: v => root.patch({ motionSpeed: v })
            }

            StageNavRow {
                icon: "text_fields"
                title: "Fonts"
                subtitle: (root.general.defaultFont ?? "Rubik") + " and " + (root.general.displayFont ?? "Titan One")
                target: "fonts"
            }

            StageNavRow {
                icon: "movie"
                title: "Video wallpaper"
                subtitle: ServiceVideoWall.sourceIsVideo ? root.videoStatus : "Pick a video in the wallpaper panel to play it"
                target: "videowall"
            }

            StageRow {
                icon: "menu_book"
                title: "Kindle mode"
                subtitle: "Fixed e-ink greys for the shell and your apps"
                target: "kindle"

                CustomToogle {
                    isToggleOn: KindleMode.active
                    onToggled: state => root.setKindle(state)
                }
            }
        }

        StageLazy {
            stageId: "wallpaper"

            StagePage {
                stageId: "wallpaper"
                title: "Wallpaper"

                StageNavRow {
                    title: "Folder"
                    subtitle: "New wallpapers are picked at random from here"
                    value: root.wallpaperDir
                    onClicked: {
                        GlobalStates.fileDialogOpen = true
                        folderPicker.open()
                    }
                }

                StageChoiceRow {
                    title: "Fit"
                    locked: ServiceVideoWall.wanted
                    subtitle: ServiceVideoWall.wanted ? "Not used while a video plays: videos always cover the screen"
                        : root.fill === "fill" ? "Stretched to the screen edges"
                        : root.fill === "full" ? "The whole image, with bars where it doesn't reach"
                        : "Covers the screen, trimming what doesn't fit"
                    options: Settings.wallpaperFills
                    current: root.fill
                    onPicked: v => root.patchGeneral({ wallpaperFill: v })
                }

                StageSwitchRow {
                    title: "Depth camera"
                    locked: ServiceVideoWall.wanted
                    subtitle: ServiceVideoWall.wanted ? "Not used while a video plays"
                        : "The wallpaper moves in 3D when a panel or Settings opens"
                    checked: SettingsConfig.general.wallpaperCamera ?? true
                    onToggled: on => root.patchGeneral({ wallpaperCamera: on })
                }

                StageChoiceRow {
                    title: "Wallpaper panel opens"
                    subtitle: "Where the picker shows up"
                    options: [{ value: "dock", label: "From the item" }, { value: "center", label: "Centre panel" }]
                    current: SettingsConfig.general.wallpaperPanelMode ?? "dock"
                    onPicked: v => root.patchGeneral({ wallpaperPanelMode: v })
                }

                StageFieldRow {
                    title: "Wallhaven key"
                    subtitle: "Optional. Lets the online wallpaper search show adult content and search faster"
                    fieldIcon: "key"
                    secret: true
                    allowEmpty: true
                    text: SettingsConfig.wallhaven.apiKey ?? ""
                    placeholder: "Paste your key"
                    onSubmitted: t => SettingsConfig.wallhaven = Object.assign({}, SettingsConfig.wallhaven, { apiKey: t })
                }
            }
        }

        StageLazy {
            stageId: "videowall"

            StagePage {
                stageId: "videowall"
                title: "Video wallpaper"

                StageHero {
                    tone: ServiceVideoWall.playing ? "primary" : "plain"
                    icon: ServiceVideoWall.playing ? "play_circle" : ServiceVideoWall.engineState === "asleep" ? "bedtime" : "movie"
                    title: ServiceVideoWall.sourceIsVideo ? ServiceVideoWall.source.split("/").pop() : "No video in use"
                    subtitle: root.videoStatus

                    M3Button {
                        visible: ServiceVideoWall.sourceIsVideo && ServiceVideoWall.built
                        icon: ServiceVideoWall.enabled && ServiceVideoWall.playing ? "pause" : "play_arrow"
                        label: ServiceVideoWall.enabled && ServiceVideoWall.playing ? "Pause" : "Play"
                        onClicked: ServiceVideoWall.togglePlay()
                    }

                    M3Button {
                        variant: "tonal"
                        icon: "swap_horiz"
                        label: "Change"
                        onClicked: GlobalStates.wallpaperOpen = true
                    }
                }

                PluginBuildRow {
                    plugin: "video"
                    name: "The video player"
                    unlocks: "play videos as wallpapers"
                }

                StageHeading { text: "Playback" }

                StageSwitchRow {
                    locked: !ServiceVideoWall.built
                    title: "Play video"
                    subtitle: ServiceVideoWall.built ? "Off shows the still frame, which also sets your colours" : "Build the video player first"
                    checked: ServiceVideoWall.enabled && ServiceVideoWall.built
                    onToggled: on => root.patchGeneral({ videoWallpaper: on })
                }

                StageChoiceRow {
                    title: "Pause when"
                    subtitle: "Always paused while locked and in game mode"
                    dropdownWidth: 210
                    options: [
                        { value: "never", label: "Never" },
                        { value: "fullscreen", label: "A window is fullscreen" },
                        { value: "windows", label: "Any window is open" }
                    ]
                    current: ServiceVideoWall.pauseWhen
                    onPicked: v => root.patchGeneral({ videoPauseWhen: v })
                }

                StageSwitchRow {
                    title: "Pause on battery"
                    subtitle: "Plays again when you plug in"
                    checked: ServiceVideoWall.pauseOnBattery
                    onToggled: on => root.patchGeneral({ videoPauseBattery: on })
                }

                StageSpinRow {
                    title: "Free memory after"
                    subtitle: "Seconds paused before the engine lets go of its video memory, keeping the frame on screen. 0 keeps it"
                    from: 0
                    to: 300
                    step: 5
                    suffix: " s"
                    current: ServiceVideoWall.sleepAfter
                    onStepped: v => root.patchGeneral({ videoSleepAfter: v })
                }

                StageHeading { text: "Quality"; aside: root.videoCost }

                StageChoiceRow {
                    title: "Frame rate"
                    subtitle: "60 fps costs about 3.6% CPU, 30 about 2%"
                    options: [{ value: 24, label: "24 fps" }, { value: 30, label: "30 fps" }, { value: 60, label: "60 fps" }]
                    current: ServiceVideoWall.fps
                    onPicked: v => root.patchGeneral({ videoFps: Number(v) })
                }

                StageChoiceRow {
                    title: "Resolution"
                    subtitle: "720p halves the video memory and looks soft on big screens"
                    options: [{ value: "screen", label: "Screen" }, { value: "720", label: "720p" }]
                    current: ServiceVideoWall.resolution
                    onPicked: v => root.patchGeneral({ videoResolution: v })
                }

                StageChoiceRow {
                    title: "Speed"
                    subtitle: "Slower clips look calmer behind windows"
                    options: [{ value: 0.5, label: "0.5×" }, { value: 0.75, label: "0.75×" }, { value: 1, label: "1×" }]
                    current: ServiceVideoWall.speed
                    onPicked: v => root.patchGeneral({ videoSpeed: Number(v) })
                }

                StageSwitchRow {
                    title: "Convert videos"
                    subtitle: "Re-encode on the GPU to the frame rate and size above, once per video. Makes resuming fast"
                    checked: ServiceVideoWall.convert
                    onToggled: on => root.patchGeneral({ videoConvert: on })
                }

                StageHeading { text: "Engine"; aside: "separate process" }

                StageInfoRow {
                    title: "Engine"
                    value: "nebula-videowall · zero-copy VA-API"
                }

                StageInfoRow {
                    title: "Playing from"
                    value: ServiceVideoWall.running ? ServiceVideoWall.playable.split("/").pop() : "—"
                }
            }
        }

        StageLazy {
            stageId: "colours"

            StagePage {
                stageId: "colours"
                title: "Colours"

                Component.onCompleted: appsListProc.running = true

                ThemePresets {
                    visible: root.presetOn && !KindleMode.active
                    details: true
                }

                StageRow {
                    visible: !root.presetOn && !KindleMode.active
                    title: "Main colour"
                    subtitle: themeSeeds.seeds.length > 1
                        ? "Other colours found in this wallpaper; the first is picked automatically"
                        : "This wallpaper has one clear colour"

                    SeedSwatches {
                        id: themeSeeds
                        path: ServiceWallpaper.currentSource
                        disc: 28
                    }
                }

                StageHeading { text: "Apps that follow your colours" }

                StageNote {
                    Layout.topMargin: 2
                    icon: "palette"
                    content: "Picked apps get your colours whenever the theme changes. Turning one off leaves its current colours in place."
                }

                Repeater {
                    model: root.themeApps.length > 0 ? root.appGroups : []

                    ColumnLayout {
                        id: appGroup
                        required property var modelData
                        required property int index
                        readonly property bool stageDense: true
                        readonly property var apps: root.themeApps.filter(a => a.group === appGroup.modelData.id)
                        Layout.fillWidth: true
                        Layout.topMargin: appGroup.index > 0 ? 9 : 0
                        spacing: 3

                        CustomText {
                            Layout.leftMargin: 6
                            Layout.bottomMargin: 2
                            content: appGroup.modelData.title
                            size: 12
                            customColor: Colors.outline
                        }

                        Repeater {
                            model: appGroup.apps

                            StageSwitchRow {
                                id: appRow
                                required property var modelData
                                title: appRow.modelData.name
                                subtitle: appRow.modelData.installed ? appRow.modelData.note
                                    : (appRow.modelData.hint || "Not installed")
                                locked: !appRow.modelData.installed
                                checked: appRow.modelData.installed && root.appOn(appRow.modelData.id)
                                onToggled: on => root.setApp(appRow.modelData.id, on)
                            }
                        }
                    }
                }
            }
        }

        StageLazy {
            stageId: "kindle"

            StagePage {
                stageId: "kindle"
                title: "Kindle mode"

                StageCard {
                    first: true
                    icon: "menu_book"
                    title: "Kindle mode"
                    subtitle: "Fixed e-ink greys for the shell and your apps"
                    switchable: true
                    checked: KindleMode.active
                    onToggled: on => root.setKindle(on)
                }

                StageGap { slim: true }

                StageSwitchRow {
                    locked: !KindleMode.active
                    title: "Outlines instead of shadows"
                    subtitle: "The bar, dock and panels get a 2 px edge and panel shadows switch off"
                    checked: root.theme.kindleOutlines ?? true
                    onToggled: on => root.patchTheme({ kindleOutlines: on })
                }

                StageChoiceRow {
                    locked: !KindleMode.active
                    title: "Wallpaper"
                    subtitle: {
                        const w = root.theme.kindleWallpaper ?? "blank"
                        if (w === "eink")
                            return "Your wallpaper in the Kindle's 16 greys"
                        if (w === "grey")
                            return "Your wallpaper, in greys"
                        if (w === "keep")
                            return "Your wallpaper, unchanged"
                        return "A plain page behind the windows"
                    }
                    options: [
                        { value: "blank", label: "Blank page", icon: "description" },
                        { value: "eink", label: "E-ink", icon: "gradient" },
                        { value: "grey", label: "Greyscale", icon: "filter_b_and_w" },
                        { value: "keep", label: "Keep mine", icon: "wallpaper" }
                    ]
                    current: root.theme.kindleWallpaper ?? "blank"
                    onPicked: v => root.patchTheme({ kindleWallpaper: v })
                }

                StageSwitchRow {
                    locked: !KindleMode.active
                    title: "Grey app icons"
                    subtitle: "Dock, launcher, tray, window title and notification icons lose their colour"
                    checked: root.theme.kindleGreyIcons ?? true
                    onToggled: on => root.patchTheme({ kindleGreyIcons: on })
                }

                StageSwitchRow {
                    locked: !KindleMode.active
                    title: "Grey terminal colours"
                    subtitle: (root.theme.kindleGreyAnsi ?? false) ? "Terminal colours become grey tones" : "Terminals keep their normal colours"
                    checked: root.theme.kindleGreyAnsi ?? false
                    onToggled: on => {
                        root.patchTheme({ kindleGreyAnsi: on })
                        kindleAnsiApply.restart()
                    }
                }

            }
        }

        StageLazy {
            stageId: "fonts"

            StagePage {
                stageId: "fonts"
                title: "Fonts"

                StageDropdownRow {
                    title: "Body font"
                    subtitle: "Applied to all UI text"
                    options: Settings.fonts
                    current: root.general.defaultFont ?? "Rubik"
                    onPicked: name => root.patch({ defaultFont: name })
                }

                StageDropdownRow {
                    title: "Display font"
                    subtitle: "Clocks, dates and headings"
                    options: Settings.displayFonts
                    current: root.general.displayFont ?? "Titan One"
                    onPicked: name => root.patch({ displayFont: name })
                }

                StageChoiceRow {
                    title: "Font size"
                    subtitle: "Scale applied to all text"
                    options: root.scales
                    current: root.general.fontScale ?? "normal"
                    onPicked: v => root.patch({ fontScale: v })
                }

                StageDropdownRow {
                    title: "Font weight"
                    subtitle: "Default weight for body text"
                    options: root.weights.map(w => w.label)
                    current: root.weights.find(w => w.value === root.fontWeight)?.label ?? ""
                    onPicked: name => root.patch({ fontWeight: root.weights.find(w => w.label === name).value })
                }
            }
        }

        StageLazy {
            stageId: "motion"

            StagePage {
                stageId: "motion"
                title: "Animations"

                StageChoiceRow {
                    title: "Motion style"
                    subtitle: (root.general.motionScheme ?? "expressive") === "standard"
                        ? "Smooth curves that settle without bouncing"
                        : "Springy curves with a little overshoot, like Material 3 Expressive"
                    options: [
                        { value: "expressive", label: "Expressive", icon: "airwave" },
                        { value: "standard", label: "Standard", icon: "trending_flat" }
                    ]
                    current: root.general.motionScheme ?? "expressive"
                    onPicked: v => root.patch({ motionScheme: v })
                }

                StageHeading { text: "Startup and shutdown" }

                StageSwitchRow {
                    title: "Opening animation"
                    subtitle: (root.general.startupAnimation ?? true)
                        ? "The wallpaper comes into focus, blocks spring in from the edge and widgets sharpen"
                        : "The shell appears without an animation"
                    checked: root.general.startupAnimation ?? true
                    onToggled: on => root.patch({ startupAnimation: on })
                }

                StageRow {
                    title: "Preview"
                    subtitle: "Plays the opening animation now, as it looks after you log in"
                    locked: ServiceArrival.chosen === "off"

                    M3Button {
                        variant: "tonal"
                        icon: "play_arrow"
                        label: "Play"
                        onClicked: ServiceArrival.preview(false)
                    }
                }

                StageSwitchRow {
                    title: "Shutdown animation"
                    subtitle: (root.general.shutdownAnimation ?? true)
                        ? "The bar folds into a small pill before the screen goes dark"
                        : "Shutting down and restarting happen straight away"
                    checked: root.general.shutdownAnimation ?? true
                    onToggled: on => root.patch({ shutdownAnimation: on })
                }

                StageHeading { text: "Bar panels" }

                StageChoiceRow {
                    title: "Panel opening"
                    subtitle: (root.general.panelMorph ?? "default") === "shared"
                        ? "The item you click turns into its panel, and its icon flies into place"
                        : "Panels grow out of the bar from the item you click"
                    options: [
                        { value: "default", label: "Grow", icon: "expand_content" },
                        { value: "shared", label: "Shared elements", icon: "join" }
                    ]
                    current: root.general.panelMorph ?? "default"
                    onPicked: v => root.patch({ panelMorph: v })
                }

                StageSwitchRow {
                    title: "Slide between panels"
                    subtitle: Settings.panelSwapSlide
                        ? "Moving from one panel to the next slides the content toward the new item"
                        : "The next panel fades in where the last one was"
                    checked: Settings.panelSwapSlide
                    onToggled: on => root.patch({ panelSwapSlide: on })
                }

                StageChoiceRow {
                    title: "Power panel"
                    subtitle: Settings.powerPanelStyle === "slide"
                        ? "Slide across to log out, restart or shut down"
                        : "Log out, Restart and Shut down grow over the panel and ask once"
                    options: [
                        { value: "takeover", label: "Takeover", icon: "open_in_full" },
                        { value: "slide", label: "Slide", icon: "keyboard_double_arrow_right" }
                    ]
                    current: Settings.powerPanelStyle
                    onPicked: v => root.patch({ powerPanelStyle: v })
                }

                StageChoiceRow {
                    title: "Battery ring"
                    subtitle: Settings.batteryRing === "clock"
                        ? "The ring in the battery panel is a clock, from now to when it is full or empty"
                        : "The ring in the battery panel shows how much charge there is"
                    options: [
                        { value: "charge", label: "Charge", icon: "battery_charging_full" },
                        { value: "clock", label: "Clock", icon: "schedule" }
                    ]
                    current: Settings.batteryRing
                    onPicked: v => root.patch({ batteryRing: v })
                }

                StageSwitchRow {
                    title: "Gliding hover"
                    subtitle: Settings.hoverGlide ? "One highlight slides from item to item in the bar, dock, launcher, menus and lists"
                        : "Each item lights up on its own"
                    checked: Settings.hoverGlide
                    onToggled: on => root.patch({ hoverGlide: on })
                }

                StageHeading { text: "Windows" }

                StageSwitchRow {
                    title: "Zoom in when opening"
                    subtitle: Settings.panelZoom
                        ? "Settings, centre panels and Tools grow in slightly as they fade in"
                        : "They only fade in, which keeps text sharp the whole way"
                    checked: Settings.panelZoom
                    onToggled: on => root.patch({ panelZoom: on })
                }
            }
        }
    }
}
