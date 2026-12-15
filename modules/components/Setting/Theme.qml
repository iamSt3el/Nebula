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

Item {
    id: root
    anchors.fill: parent

    readonly property var theme: SettingsConfig.theme ?? ({})
    readonly property string scheme: root.theme.matugenScheme ?? "scheme-content"
    readonly property string schemeLabel: root.prettyScheme(root.scheme)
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
    readonly property var followers: {
        const ids = root.theme.themeApps
        return Array.isArray(ids) ? ids.map(id => root.appNames[id] ?? id) : ["Every installed app"]
    }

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


    component SchemeChip: Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: chip
        required property var modelData
        readonly property string value: chip.modelData.name
        readonly property bool active: root.scheme === chip.value
        readonly property bool kindle: chip.value === "scheme-kindle"
        readonly property var dots: chip.kindle ? ["#000000", "#eeeeee", "#ffffff"]
            : chip.active ? [Colors.primary, Colors.secondaryContainer, Colors.tertiary] : []
        Layout.fillWidth: true
        implicitHeight: 44
        radius: 14
        color: chip.active ? Colors.primary : chipArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainer

        Row {
            anchors.centerIn: parent
            spacing: 10
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: chip.dots.length > 0
                spacing: -5
                Repeater {
                    model: chip.dots
                    Rectangle {
                        required property var modelData
                        width: 16
                        height: 16
                        radius: 8
                        color: modelData
                        border.width: 1.5
                        border.color: Colors.outlineVariant
                    }
                }
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: root.prettyScheme(chip.value)
                size: 13
                customColor: chip.active ? Colors.primaryText : Colors.surfaceText
            }
        }

        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (chip.active)
                    return
                const t = SettingsConfig.theme
                root.patchTheme(chip.kindle ? { matugenScheme: chip.value, kindlePrevScheme: t.matugenScheme }
                                            : { matugenScheme: chip.value })
                ServiceWallpaper.reapply()
            }
        }
    }

    component Pin: Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: pin
        property string number: ""
        property string label: ""
        property string target: ""
        implicitWidth: pinRow.implicitWidth + 16
        implicitHeight: 30
        radius: 15
        color: pinArea.containsMouse ? Qt.alpha(Colors.surfaceContainerHighest, 0.95) : Qt.alpha(Colors.surface, 0.86)

        Row {
            id: pinRow
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: 11
                color: Colors.primary

                CustomText {
                    anchors.centerIn: parent
                    content: pin.number
                    size: 11
                    weight: 600
                    customColor: Colors.primaryText
                }
            }

            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: pin.label
                size: 12
                weight: 500
            }
        }

        MouseArea {
            id: pinArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: stages.push(pin.target, pin)
        }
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

            CustomCard {
                id: preview
                autoRadius: false; topRadius: 28; bottomRadius: 28

                readonly property string wpPath: Colors.wallpaper ?? ""
                readonly property bool hasWallpaper: wpPath.length > 0
                readonly property string wpName: hasWallpaper ? wpPath.substring(wpPath.lastIndexOf("/") + 1) : "No wallpaper"
                readonly property int wsCount: Math.max(1, Math.min(6, root.general.workspaceCount ?? 10))
                readonly property string greeting: clock.hours < 12 ? "Good morning" : clock.hours < 18 ? "Good afternoon" : "Good evening"

                ClippingRectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: desk
                    Layout.fillWidth: true
                    implicitHeight: 340
                    radius: 20
                    color: Colors.surfaceContainerHighest

                    Image {
                        anchors.fill: parent
                        visible: preview.hasWallpaper
                        source: !preview.hasWallpaper ? ""
                            : KindleMode.wallpaper !== "keep" && WallpaperTheme.wallpaperScreen !== "" ? WallpaperTheme.wallpaperScreen
                            : preview.wpPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(1280, 680)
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
                        x: 22
                        y: parent.height - height - 22
                        width: 236
                        height: deskPanelCol.implicitHeight + 28
                        radius: 20
                        color: Qt.alpha(Colors.surfaceContainer, 0.93)

                        ColumnLayout {
                            id: deskPanelCol
                            x: 16
                            y: 14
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

                    Pin { x: Math.round(parent.width * 0.55); y: 150; number: "1"; label: "Wallpaper"; target: "wallpaper" }
                    Pin { x: parent.width - width - 22; y: 50; number: "2"; label: "Bar"; target: "bar" }
                    Pin { x: 40; y: 50; number: "3"; label: "Workspaces"; target: "workspaces" }
                    Pin { x: deskPanel.x + deskPanel.width - 30; y: deskPanel.y - height / 2; number: "4"; label: "Fonts"; target: "fonts" }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 14

                    Row {
                        spacing: -8
                        Repeater {
                            model: KindleMode.active ? ["#000000", "#555555", "#999999", "#dddddd", "#ffffff"]
                                : [Colors.primary, Colors.secondary, Colors.tertiaryContainer, Colors.primaryContainer, Colors.surfaceContainerHighest]
                            Rectangle {
                                required property var modelData
                                width: 30
                                height: 30
                                radius: 15
                                color: modelData
                                border.width: 3
                                border.color: Colors.surfaceContainerHigh
                            }
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        radius: 11
                        color: Colors.primary

                        CustomText {
                            anchors.centerIn: parent
                            content: "5"
                            size: 11
                            weight: 600
                            customColor: Colors.primaryText
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: schemeCol.implicitHeight

                        ColumnLayout {
                            id: schemeCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            CustomText {
                                Layout.fillWidth: true
                                content: KindleMode.active ? "Kindle greys" : root.schemeLabel + " colours"
                                size: 14
                                elide: Text.ElideRight
                            }

                            CustomText {
                                Layout.fillWidth: true
                                content: preview.hasWallpaper ? "Picked from the wallpaper" : Settings.activeTheme + " theme"
                                size: 12
                                elide: Text.ElideRight
                                customColor: Colors.outline
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stages.push("colours")
                        }
                    }

                    M3ButtonGroup {
                        Layout.preferredHeight: 36
                        height: 36
                        textSize: 13
                        iconSize: 16
                        model: [{ value: "light", label: "Light", icon: "light_mode" }, { value: "dark", label: "Dark", icon: "dark_mode" }]
                        activeCheck: v => (root.theme.matugenTheme ?? "dark") === v
                        onSegmentClicked: v => ServiceWallpaper.flipMode(v)
                    }

                    M3Button {
                        variant: "tonal"
                        icon: "edit"
                        label: "Edit the bar"
                        onClicked: root.editBar()
                    }
                }
            }

            StageHeading { text: "Picture" }

            StageNavRow {
                icon: "wallpaper"
                badge: "1"
                title: "Wallpaper"
                subtitle: preview.wpName + " · " + (ServiceVideoWall.wanted ? "video" : root.fill) + " · " + Settings.transitionOrDefault(root.theme.transitionType)
                target: "wallpaper"
            }

            StageNavRow {
                icon: "travel_explore"
                title: "Wallhaven"
                subtitle: "Search and download wallpapers online"
                value: (SettingsConfig.wallhaven.apiKey ?? "") !== "" ? "Key set" : "No key"
                target: "wallhaven"
            }


            StageHeading { text: "Colour" }

            StageNavRow {
                icon: "style"
                title: "Theme"
                subtitle: KindleMode.active && root.presetOn ? "Paused while Kindle mode is on"
                    : root.presetOn ? "Shell and apps use " + root.presetName + " instead of the wallpaper"
                    : "Catppuccin, Dracula, Nord, Gruvbox and more"
                value: root.presetOn ? root.presetName : "Off"
                target: "presets"
            }

            StageNavRow {
                icon: "palette"
                badge: "5"
                title: "Colours"
                subtitle: KindleMode.active ? "Kindle greys"
                    : root.presetOn ? root.presetName + " theme · " + (Array.isArray(root.theme.themeApps) ? root.followers.length + " apps follow it" : "every app follows it")
                    : root.schemeLabel + " scheme · " + (Array.isArray(root.theme.themeApps) ? root.followers.length + " apps follow it" : "every app follows it")
                target: "colours"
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

            StageHeading { text: "Text and bar" }

            StageNavRow {
                icon: "text_fields"
                badge: "4"
                title: "Fonts"
                subtitle: (root.general.defaultFont ?? "Rubik") + " · " + (root.general.displayFont ?? "Titan One")
                target: "fonts"
            }

            StageNavRow {
                icon: "toolbar"
                badge: "2"
                title: "Bar"
                subtitle: root.primary === "" ? "Full bar on every screen" : "Full bar on " + root.primary
                target: "bar"
            }

            StageNavRow {
                icon: "view_week"
                badge: "3"
                title: "Workspaces"
                subtitle: (root.general.workspaceCount ?? 10) + ((root.general.perMonitorWorkspaces ?? false) ? " · each screen has its own" : " · shared by every screen")
                target: "workspaces"
            }

            StageHeading { text: "Motion" }

            StageNavRow {
                icon: "animation"
                title: "Animations"
                subtitle: ((root.general.motionScheme ?? "expressive") === "standard" ? "Standard" : "Expressive")
                    + " · " + ({ relaxed: "relaxed", normal: "normal speed", quick: "quick", off: "off" })[root.general.motionSpeed ?? "normal"]
                    + " · panels " + ((root.general.panelMorph ?? "default") === "shared" ? "morph" : "grow")
                target: "motion"
            }
        }

        StageLazy {
            stageId: "wallpaper"

            StagePage {
                stageId: "wallpaper"
                title: "Wallpaper"

                StageNavRow {
                    icon: "folder"
                    title: "Folder"
                    subtitle: "New wallpapers are picked at random from here"
                    value: root.wallpaperDir
                    onClicked: {
                        GlobalStates.fileDialogOpen = true
                        folderPicker.open()
                    }
                }

                StageDropdownRow {
                    icon: "animation"
                    title: "Transition"
                    subtitle: "Animation when the wallpaper changes"
                    options: Settings.transitionTypes
                    current: Settings.transitionOrDefault(root.theme.transitionType)
                    onPicked: name => root.patchTheme({ transitionType: name })
                }

                StageGap {}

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
                    title: "Workspace glide"
                    subtitle: root.fill === "full" && !ServiceVideoWall.wanted ? "Off while the whole wallpaper is shown"
                        : "The wallpaper slides a little when you switch workspace"
                    checked: SettingsConfig.general.wallpaperGlide ?? true
                    onToggled: on => root.patchGeneral({ wallpaperGlide: on })
                }

                StageSwitchRow {
                    title: "Depth camera"
                    locked: ServiceVideoWall.wanted
                    subtitle: ServiceVideoWall.wanted ? "Not used while a video plays"
                        : "The wallpaper moves in 3D when a panel or Settings opens"
                    checked: SettingsConfig.general.wallpaperCamera ?? true
                    onToggled: on => root.patchGeneral({ wallpaperCamera: on })
                }

                StageGap {}

                StageNavRow {
                    icon: "movie"
                    title: "Video wallpaper"
                    subtitle: ServiceVideoWall.sourceIsVideo ? root.videoStatus : "Pick a video in the wallpaper panel to play it"
                    target: "videowall"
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
                        visible: ServiceVideoWall.sourceIsVideo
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

                StageHeading { text: "Playback" }

                StageSwitchRow {
                    title: "Play video"
                    subtitle: "Off shows the still frame, which also sets your colours"
                    checked: ServiceVideoWall.enabled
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

                CustomCard {
                    autoRadius: false; topRadius: 20; bottomRadius: 5
                    visible: !KindleMode.active

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            CustomText { content: "Wallpaper colours"; size: 14 }
                            CustomText {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                content: themeSeeds.seeds.length > 1
                                    ? "Other themes hiding in this wallpaper; the first is picked automatically"
                                    : "This wallpaper has one clear colour"
                                size: 12; customColor: Colors.outline
                            }
                        }
                        SeedSwatches {
                            id: themeSeeds
                            path: ServiceWallpaper.currentSource
                            disc: 28
                        }
                    }
                }

                CustomCard {
                    autoRadius: false
                    topRadius: !KindleMode.active ? 5 : 20
                    bottomRadius: 20

                    ColumnLayout {
                        spacing: 2
                        CustomText { content: "Colour scheme"; size: 14 }
                        CustomText {
                            content: KindleMode.active ? "Kindle ignores the wallpaper and uses fixed greys" : "How colours are pulled from your wallpaper"
                            size: 12; customColor: Colors.outline
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        columns: 3
                        columnSpacing: 6
                        rowSpacing: 6
                        Repeater {
                            model: Settings.matugen
                            SchemeChip {}
                        }
                    }
                }

                StageGap {}

                StageNavRow {
                    icon: "apps"
                    title: "Apps that follow your colours"
                    subtitle: Array.isArray(root.theme.themeApps)
                        ? (root.followers.length > 0 ? root.followers.join(", ") : "None, only the shell changes")
                        : "Every installed app"
                    target: "themeapps"
                }
            }
        }

        StageLazy {
            stageId: "themeapps"

            StagePage {
                stageId: "themeapps"
                title: "App theming"

                Component.onCompleted: appsListProc.running = true

                StageNote {
                    text: "Picked apps get your colours whenever the theme changes. Turning one off leaves its current colours in place."
                }

                Repeater {
                    model: root.themeApps.length > 0 ? root.appGroups : []

                    ColumnLayout {
                        id: appGroup
                        required property var modelData
                        readonly property var apps: root.themeApps.filter(a => a.group === appGroup.modelData.id)
                        Layout.fillWidth: true
                        spacing: 0

                        StageHeading { text: appGroup.modelData.title }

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

                StageSwitchRow {
                    icon: "menu_book"
                    title: "Kindle mode"
                    subtitle: "Fixed e-ink greys for the shell and your apps"
                    checked: KindleMode.active
                    onToggled: on => root.setKindle(on)
                }

                StageGap {}

                StageSwitchRow {
                    enabled: KindleMode.active
                    title: "Outlines instead of shadows"
                    subtitle: "The bar, dock and panels get a 2 px edge and panel shadows switch off"
                    checked: root.theme.kindleOutlines ?? true
                    onToggled: on => root.patchTheme({ kindleOutlines: on })
                }

                StageChoiceRow {
                    enabled: KindleMode.active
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
                    enabled: KindleMode.active
                    title: "Grey app icons"
                    subtitle: "Dock, launcher, tray, window title and notification icons lose their colour"
                    checked: root.theme.kindleGreyIcons ?? true
                    onToggled: on => root.patchTheme({ kindleGreyIcons: on })
                }

                StageSwitchRow {
                    enabled: KindleMode.active
                    title: "Grey terminal colours"
                    subtitle: (root.theme.kindleGreyAnsi ?? false) ? "Terminal colours become grey tones" : "Terminals keep their normal colours"
                    checked: root.theme.kindleGreyAnsi ?? false
                    onToggled: on => {
                        root.patchTheme({ kindleGreyAnsi: on })
                        kindleAnsiApply.restart()
                    }
                }

                StageHeading { text: "Apps that follow" }

                CustomCard {
                    autoRadius: false; topRadius: 20; bottomRadius: 20

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: root.followers
                            Rectangle {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                required property var modelData
                                width: appRow.implicitWidth + 24
                                height: 30
                                radius: 15
                                color: Colors.surfaceContainer
                                Row {
                                    id: appRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    MaterialIconSymbol { anchors.verticalCenter: parent.verticalCenter; content: "check"; iconSize: 15 }
                                    CustomText { anchors.verticalCenter: parent.verticalCenter; content: modelData; size: 12 }
                                }
                            }
                        }
                    }
                }
            }
        }

        StageLazy {
            stageId: "presets"

            StagePage {
                stageId: "presets"
                title: "Theme"

                ThemePresets {}
            }
        }

        StageLazy {
            stageId: "wallhaven"

            StagePage {
                stageId: "wallhaven"
                title: "Wallhaven"

                StageFieldRow {
                    icon: "key"
                    title: "API key"
                    subtitle: "Optional. Needed for adult content and faster searches"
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
            stageId: "fonts"

            StagePage {
                stageId: "fonts"
                title: "Fonts"

                StageDropdownRow {
                    icon: "text_fields"
                    title: "Body font"
                    subtitle: "Applied to all UI text"
                    options: Settings.fonts
                    current: root.general.defaultFont ?? "Rubik"
                    onPicked: name => root.patch({ defaultFont: name })
                }

                StageDropdownRow {
                    icon: "format_size"
                    title: "Display font"
                    subtitle: "Clocks, dates and headings"
                    options: Settings.displayFonts
                    current: root.general.displayFont ?? "Titan One"
                    onPicked: name => root.patch({ displayFont: name })
                }

                StageGap {}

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

                StageChoiceRow {
                    title: "Speed"
                    subtitle: (root.general.motionSpeed ?? "normal") === "off"
                        ? "Everything jumps straight to its end state"
                        : "Applies to every animation in the shell"
                    options: [
                        { value: "relaxed", label: "Relaxed", icon: "slow_motion_video" },
                        { value: "normal", label: "Normal", icon: "speed" },
                        { value: "quick", label: "Quick", icon: "bolt" },
                        { value: "off", label: "Off", icon: "motion_photos_off" }
                    ]
                    current: root.general.motionSpeed ?? "normal"
                    onPicked: v => root.patch({ motionSpeed: v })
                }

                StageHeading { text: "Startup and shutdown" }

                StageSwitchRow {
                    icon: "center_focus_strong"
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
                    icon: "power_settings_new"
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

                StageChoiceRow {
                    title: "Attached panels"
                    subtitle: Settings.panelAttachedMotion === "unfold"
                        ? "A thin lip runs along the bar, then the panel drops down from it"
                        : Settings.panelAttachedMotion === "slide"
                        ? "Panels open at full width and slide out of the bar"
                        : "Panels grow in width and height from the item"
                    options: [
                        { value: "unfold", label: "Unfold", icon: "unfold_more" },
                        { value: "grow", label: "Grow", icon: "open_in_full" },
                        { value: "slide", label: "Slide out", icon: "vertical_align_bottom" }
                    ]
                    current: Settings.panelAttachedMotion
                    onPicked: v => root.patch({ panelAttachedMotion: v })
                }

                StageChoiceRow {
                    title: "Joined panels"
                    subtitle: Settings.panelJoinedMotion === "stretch"
                        ? "The block stretches down at its own width, then widens into the panel"
                        : "Panels grow from the block with a little bounce"
                    options: [
                        { value: "stretch", label: "Stretch", icon: "expand" },
                        { value: "grow", label: "Grow", icon: "open_in_full" }
                    ]
                    current: Settings.panelJoinedMotion
                    onPicked: v => root.patch({ panelJoinedMotion: v })
                }

                StageSwitchRow {
                    icon: "swap_horiz"
                    title: "Slide between panels"
                    subtitle: Settings.panelSwapSlide
                        ? "Moving from one panel to the next slides the content toward the new item"
                        : "The next panel fades in where the last one was"
                    checked: Settings.panelSwapSlide
                    onToggled: on => root.patch({ panelSwapSlide: on })
                }

                StageSwitchRow {
                    icon: "swipe_right_alt"
                    title: "Gliding hover"
                    subtitle: Settings.hoverGlide ? "One highlight slides from item to item in the bar, dock, launcher, menus and lists"
                        : "Each item lights up on its own"
                    checked: Settings.hoverGlide
                    onToggled: on => root.patch({ hoverGlide: on })
                }

                StageHeading { text: "Windows" }

                StageSwitchRow {
                    icon: "zoom_in_map"
                    title: "Zoom in when opening"
                    subtitle: Settings.panelZoom
                        ? "Settings, centre panels, the cheat sheet and Tools grow in slightly as they fade in"
                        : "They only fade in, which keeps text sharp the whole way"
                    checked: Settings.panelZoom
                    onToggled: on => root.patch({ panelZoom: on })
                }
            }
        }

        StageLazy {
            stageId: "bar"

            StagePage {
                stageId: "bar"
                title: "Bar"

                StageNavRow {
                    icon: "edit"
                    title: "Bar layout"
                    subtitle: "Move, add and style bar items in edit mode"
                    onClicked: root.editBar()
                }

                StageSwitchRow {
                    icon: "partly_cloudy_day"
                    title: "Weather panel"
                    subtitle: "Clicking the temperature opens the weather panel"
                    checked: root.general.barWeatherPanel ?? true
                    onToggled: on => root.patch({ barWeatherPanel: on })
                }

                StageGap {}

                StageChoiceRow {
                    title: "Main screen"
                    subtitle: root.primary === "" ? "Every screen shows the full bar" : root.primary + " shows the full bar; the others show a minimal one"
                    options: [{ value: "", label: "All", icon: "devices" }].concat(ServiceDisplay.monitorList.map(m => ({ value: m.name, label: m.name })))
                    current: root.primary
                    onPicked: v => root.patch({ primaryMonitor: v })
                }
            }
        }

        StageLazy {
            stageId: "workspaces"

            StagePage {
                stageId: "workspaces"
                title: "Workspaces"

                StageSliderRow {
                    title: "Workspace count"
                    subtitle: "How many the bar shows"
                    from: 1
                    to: 20
                    step: 1
                    current: root.general.workspaceCount ?? 10
                    onCommitted: v => root.patch({ workspaceCount: Math.round(v) })
                }

                StageSwitchRow {
                    title: "Each screen has its own"
                    subtitle: "A monitor shows only its own workspaces"
                    checked: root.general.perMonitorWorkspaces ?? false
                    onToggled: on => root.patch({ perMonitorWorkspaces: on })
                }
            }
        }
    }
}
