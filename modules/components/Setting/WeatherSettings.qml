import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import Qt.labs.platform

Item {
    id: root
    anchors.fill: parent

    readonly property var weather: SettingsConfig.weather ?? ({})
    readonly property bool metric: root.weather.useMetric ?? true
    readonly property int refresh: Math.max(5, root.weather.refreshInterval ?? 15)

    function patch(p) {
        SettingsConfig.weather = Object.assign({}, SettingsConfig.weather, p)
    }

    readonly property var rec: SettingsConfig.recording ?? ({})
    readonly property var shot: SettingsConfig.screenshot ?? ({})
    readonly property bool audioOn: root.rec.audioEnabled ?? false
    readonly property string shutterName: (root.shot.soundPath ?? "") === "" ? "" : root.shot.soundPath.split("/").pop()

    function patchRec(p) {
        SettingsConfig.recording = Object.assign({}, SettingsConfig.recording, p)
    }

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property var dashParts: ["dashProfile", "dashToggles", "dashSliders", "dashMedia", "dashStats"]
    readonly property int dashShown: root.dashParts.filter(k => root.general[k] ?? true).length
    readonly property bool launcherCentred: ServiceLauncher.position === "center"
    readonly property bool launcherMatched: (root.general.launcherRadius ?? -1) < 0
    readonly property bool readingOn: Features.reading && ServiceReading.active

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    function patchShot(p) {
        SettingsConfig.screenshot = Object.assign({}, SettingsConfig.screenshot, p)
    }

    function pick(dialog) {
        GlobalStates.fileDialogOpen = true
        dialog.open()
    }

    FileDialog {
        id: soundFilePicker
        title: "Select a shutter sound file"
        nameFilters: ["WAV files (*.wav)"]
        onAccepted: {
            root.patchShot({ soundPath: Paths.fromUrl(soundFilePicker.file) })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    FolderDialog {
        id: recFolderPicker
        title: "Select recording output folder"
        onAccepted: {
            root.patchRec({ outputPath: Paths.fromUrl(recFolderPicker.folder) })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    FolderDialog {
        id: shotFolderPicker
        title: "Select screenshot output folder"
        onAccepted: {
            root.patchShot({ outputPath: Paths.fromUrl(shotFolderPicker.folder) })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    readonly property var hourly: Features.weather ? (ServiceWeather.todayHourly ?? []).slice(1, 6) : []
    readonly property var captures: ServiceCaptures.items ?? []
    readonly property var shots: root.captures.filter(c => c.kind !== "video")
    readonly property var clips: root.captures.filter(c => c.kind === "video")
    readonly property var shotTiles: root.shots.length > 4 ? root.shots.slice(0, 3) : root.shots.slice(0, 4)

    readonly property var feeds: Features.events ? ServiceEvents.feeds : []
    readonly property int feedsOn: root.feeds.filter(f => f.on).length
    property string editUrl: ""
    readonly property var editFeed: root.feeds.find(f => f.url === root.editUrl) ?? null
    property string addError: ""
    property string armedRemove: ""

    Timer {
        id: disarmRemove
        interval: 3000
        onTriggered: root.armedRemove = ""
    }

    function feedStatus(f) {
        if (!f)
            return ""
        if (!f.on)
            return "Hidden"
        const i = ServiceEvents.info[f.url]
        if (!i)
            return ServiceEvents.loading ? "Loading…" : "Not loaded yet"
        switch (i.status) {
        case "ok":
            return i.count === 1 ? "1 event" : i.count + " events"
        case "cached":
            return "Offline · showing the last copy"
        case "notCalendar":
            return "This link isn't an iCal calendar"
        default:
            return "Couldn't reach this link"
        }
    }

    readonly property bool feedsLive: Features.events && GlobalStates.settingsOpen
    property bool feedsHeld: false

    function holdFeeds(on) {
        if (on === root.feedsHeld)
            return
        root.feedsHeld = on
        if (on)
            ServiceEvents.retain()
        else
            ServiceEvents.release()
    }

    onFeedsLiveChanged: root.holdFeeds(root.feedsLive)
    Component.onCompleted: root.holdFeeds(root.feedsLive)
    Component.onDestruction: root.holdFeeds(false)

    StageView {
        id: stages

        StagePage {
            stageId: "front"

            CustomCard {
                autoRadius: false; topRadius: 28; bottomRadius: 28
                color: Colors.surfaceContainer

                Component.onCompleted: if (root.captures.length === 0) ServiceCaptures.refresh()

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    spacing: 8

                    CustomText {
                        Layout.fillWidth: true
                        content: "LATELY"
                        size: 11
                        weight: 500
                        customColor: Colors.outline
                    }

                    M3IconButton {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        icon: "refresh"
                        iconSize: 18
                        visible: Features.weather
                        tip: Features.weather && ServiceWeather.isLoading ? "Refreshing" : "Refresh the weather"
                        enabled: Features.weather && !ServiceWeather.isLoading
                        onClicked: ServiceWeather.refresh()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: weatherTile
                        readonly property bool hasReading: Features.weather && ServiceWeather.located && !ServiceWeather.notFound
                                                           && !ServiceWeather.hasError && !!ServiceWeather.currentCondition
                        visible: Features.weather
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        implicitHeight: 132
                        radius: 20
                        color: Colors.tertiaryContainer

                        ColumnLayout {
                            visible: !weatherTile.hasReading
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIconSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                content: !Features.weather || ServiceWeather.located ? "cloud_off" : "location_on"
                                iconSize: 26
                                fill: 1
                                customColor: Colors.tertiaryContainerText
                            }

                            CustomText {
                                Layout.alignment: Qt.AlignHCenter
                                content: Features.weather ? ServiceWeather.emptyText : ""
                                size: 12
                                customColor: Colors.tertiaryContainerText
                            }
                        }

                        ColumnLayout {
                            visible: weatherTile.hasReading
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                CustomText {
                                    content: Features.weather ? ServiceWeather.temperature : ""
                                    family: SettingsConfig.general.displayFont ?? "Rubik"
                                    renderType: Text.QtRendering
                                    size: 30
                                    customColor: Colors.tertiaryContainerText
                                }

                                CustomText {
                                    Layout.fillWidth: true
                                    content: Features.weather ? ServiceWeather.description + " in " + ServiceWeather.cityName : ""
                                    size: 12
                                    weight: 500
                                    elide: Text.ElideRight
                                    customColor: Colors.tertiaryContainerText
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Row {
                                id: hourRow
                                Layout.fillWidth: true
                                visible: root.hourly.length > 0

                                Repeater {
                                    model: root.hourly

                                    ColumnLayout {
                                        required property var modelData
                                        width: hourRow.width / Math.max(1, root.hourly.length)
                                        spacing: 3

                                        CustomText {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: String(modelData.time).replace(" ", "")
                                            size: 11
                                            weight: 500
                                            customColor: Colors.tertiaryContainerText
                                        }

                                        MaterialIconSymbol {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: ServiceWeather.getWeatherIcon(modelData.weatherCode).icon
                                            iconSize: 18
                                            fill: 1
                                            customColor: Colors.tertiaryContainerText
                                        }

                                        CustomText {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: root.metric ? modelData.tempC : modelData.tempF
                                            size: 11
                                            weight: 600
                                            customColor: Colors.tertiaryContainerText
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        implicitHeight: 132
                        radius: 20
                        color: Colors.primaryContainer

                        GridLayout {
                            visible: root.shots.length > 0
                            anchors.fill: parent
                            anchors.margins: 10
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: root.shotTiles

                                ClippingRectangle {
                                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 10
                                    color: Qt.alpha(Colors.surface, 0.3)

                                    Image {
                                        anchors.fill: parent
                                        source: (modelData.thumb !== "" ? modelData.thumb : modelData.path)
                                        sourceSize: Qt.size(240, 140)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ServiceApps.spawn(["xdg-open", modelData.path])
                                    }
                                }
                            }

                            Rectangle {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                visible: root.shots.length > 4
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 10
                                color: Qt.alpha(Colors.surface, 0.3)

                                CustomText {
                                    anchors.centerIn: parent
                                    content: "+" + (root.shots.length - 3)
                                    size: 13
                                    weight: 600
                                    customColor: Colors.primaryContainerText
                                }
                            }
                        }

                        ColumnLayout {
                            visible: root.shots.length === 0
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIconSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                content: "screenshot_region"
                                iconSize: 26
                                fill: 1
                                customColor: Colors.primaryContainerText
                            }

                            CustomText {
                                Layout.alignment: Qt.AlignHCenter
                                content: ServiceCaptures.scanning ? "Looking…" : "No screenshots yet"
                                size: 12
                                customColor: Colors.primaryContainerText
                            }
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 132
                        radius: 20
                        color: Colors.secondaryContainer

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            spacing: 6

                            MaterialIconSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                content: root.clips.length > 0 ? "play_circle" : "screen_record"
                                iconSize: 28
                                fill: 1
                                customColor: Colors.secondaryContainerText
                            }

                            CustomText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                content: root.clips.length === 0 ? "No clips yet"
                                    : (root.clips.length === 1 ? "1 clip" : root.clips.length + " clips") + "\n" + ServiceCaptures.clock(root.clips[0].duration)
                                size: 11
                                weight: 600
                                wrapMode: Text.WordWrap
                                customColor: Colors.secondaryContainerText
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.clips.length > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: ServiceApps.spawn(["xdg-open", root.clips[0].path])
                        }
                    }
                }
            }

            StageCard {
                icon: "partly_cloudy_day"
                title: "Weather"
                switchable: true
                checked: Features.weather
                onToggled: on => Features.set("weather", on)
                subtitle: Features.weather && ServiceWeather.lastUpdated ? "Last updated " + Qt.formatTime(ServiceWeather.lastUpdated, "h:mm AP") : "For the bar, widgets and panels"
                more: 2
                target: Features.weather ? "weather" : ""

                StageNavRow {
                    title: "Location"
                    subtitle: root.weather.locationMode === "file" ? "Coordinates from a file" : "City name or coordinates"
                    value: root.weather.locationMode === "file" ? "From file" : (root.weather.location ?? "") !== "" ? root.weather.location : "Not set"
                    target: "location"
                }

                StageDropdownRow {
                    title: "Units"
                    subtitle: "Temperature, wind and distance"
                    options: ["Metric (°C)", "Imperial (°F)"]
                    current: root.metric ? "Metric (°C)" : "Imperial (°F)"
                    dropdownWidth: 160
                    onPicked: name => root.patch({ useMetric: name === "Metric (°C)" })
                }
            }

            StageCard {
                icon: "event"
                title: "Online calendars"
                switchable: true
                checked: Features.events
                onToggled: on => Features.set("events", on)
                subtitle: root.feeds.length === 0 ? "Google, Outlook, iCloud or any iCal link" : root.feedsOn + " of " + root.feeds.length + " shown"

                controls: M3IconButton {
                    visible: root.feeds.length > 0
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    icon: "refresh"
                    iconSize: 18
                    iconColor: Colors.outline
                    tip: Features.events && ServiceEvents.loading ? "Refreshing" : "Refresh now"
                    enabledButton: Features.events && !ServiceEvents.loading
                    onClicked: ServiceEvents.refresh()
                }

                Repeater {
                    model: root.feeds

                    StageRow {
                        id: feedRow

                        required property var modelData

                        icon: feedRow.modelData.on ? "event" : "event_busy"
                        title: ServiceEvents.nameOf(feedRow.modelData)
                        subtitle: root.feedStatus(feedRow.modelData)
                        target: "calendar"
                        onClicked: root.editUrl = feedRow.modelData.url

                        CustomToogle {
                            isToggleOn: feedRow.modelData.on
                            onToggled: state => ServiceEvents.setFeed(feedRow.modelData.url, { on: state })
                        }
                    }
                }

                StageNavRow {
                    icon: "add"
                    title: "Add a calendar"
                    subtitle: "Paste a link, with help on where to find it"
                    target: "calendars"
                }
            }

            StageCard {
                icon: "screenshot_region"
                title: "Screenshots"
                subtitle: "Area, window and full screen"
                more: 3
                target: "screenshots"

                StageNavRow {
                    title: "Save to"
                    value: root.shot.outputPath ?? ""
                    onClicked: root.pick(shotFolderPicker)
                }

                StageSwitchRow {
                    title: "Shutter sound"
                    subtitle: root.shutterName !== "" ? root.shutterName : "No sound file set"
                    checked: root.shot.soundEnabled ?? false
                    onToggled: on => root.patchShot({ soundEnabled: on })
                }
            }

            StageCard {
                icon: "videocam"
                title: "Recording"
                subtitle: !Plugins.ready("recorder") ? "Needs to be built first. Open it to build"
                    : [root.rec.codec, (root.rec.muxer ?? "").toUpperCase(), (root.rec.framerate ?? "") + " fps"].filter(v => !!v).join(" · ")
                more: 8
                target: "recording"

                StageNavRow {
                    title: "Save to"
                    value: root.rec.outputPath ?? ""
                    onClicked: root.pick(recFolderPicker)
                }

                StageSwitchRow {
                    title: "Record audio"
                    subtitle: root.audioOn ? [root.rec.audioSource, root.rec.audioCodec, root.rec.audioBitrate].join(" · ") : "Video only"
                    checked: root.audioOn
                    onToggled: on => root.patchRec({ audioEnabled: on })
                }
            }

            StageCard {
                icon: "apps"
                title: "App launcher"
                subtitle: "Finds apps, and does sums, commands and emoji"
                more: root.launcherCentred ? 6 : 4
                target: "launcher"

                StageChoiceRow {
                    title: "Opens"
                    subtitle: "Where the launcher shows up"
                    options: [{ value: "item", label: "From item" }, { value: "block", label: "From widget" }, { value: "center", label: "Centre" }]
                    current: ServiceLauncher.position
                    onPicked: v => root.patchGeneral({ launcherPosition: v })
                }

                StageChoiceRow {
                    title: "Sort apps"
                    options: [{ value: "az", label: "A to Z" }, { value: "used", label: "Most used" }]
                    current: ServiceLauncher.sortMode
                    onPicked: v => root.patchGeneral({ launcherSort: v })
                }
            }

            StageCard {
                icon: "content_paste"
                title: "Clipboard"
                subtitle: Features.missingTool("clipboard") ? Features.needs("clipboard") : "What you copied, ready to paste again"
                switchable: true
                checked: Features.clipboard
                onToggled: on => Features.set("clipboard", on)

                StageChoiceRow {
                    title: "Panel style"
                    options: [{ value: "list", label: "List + preview" }, { value: "fan", label: "Card fan" }, { value: "board", label: "Board" }]
                    current: root.general.clipboardStyle ?? "list"
                    onPicked: v => root.patchGeneral({ clipboardStyle: v })
                }

                StageChoiceRow {
                    title: "Clipboard opens"
                    subtitle: "Where the panel shows up"
                    options: [{ value: "dock", label: "From the item" }, { value: "center", label: "Centre panel" }]
                    current: root.general.clipboardPanelMode ?? "dock"
                    onPicked: v => root.patchGeneral({ clipboardPanelMode: v })
                }
            }

            StageGap { slim: true }

            StageNavRow {
                icon: "space_dashboard"
                title: "Dashboard"
                subtitle: root.dashShown === root.dashParts.length ? "Every section shown" : root.dashShown + " of " + root.dashParts.length + " sections shown"
                target: "dashboard"
            }

            StageRow {
                icon: "eyeglasses"
                title: "Reading filter"
                subtitle: root.readingOn ? ServiceReading.filterName + " on every app" : "Warm, sepia or e-ink colours for long reading"
                target: "readingFilter"

                CustomToogle {
                    isToggleOn: root.readingOn
                    onToggled: state => Features.set("reading", state)
                }
            }

            StageNavRow {
                icon: "timer"
                title: "Focus timer"
                subtitle: ServiceFocus.focusMin + " min focus, " + ServiceFocus.shortMin + " min break"
                target: "focusTimer"
            }

            StageRow {
                icon: "lightbulb"
                title: "Smart light"
                subtitle: "A WiZ bulb that can follow your colours and music"
                target: Features.wiz ? "smartLight" : ""
                clickable: true
                onClicked: if (!Features.wiz) Features.set("wiz", true)

                CustomToogle {
                    isToggleOn: Features.wiz
                    onToggled: state => Features.set("wiz", state)
                }
            }
        }

        StageLazy {
            stageId: "launcher"

            StagePage {
                stageId: "launcher"
                title: "App launcher"

                StageHeading { text: "Search modes"; Layout.topMargin: 0 }

                StageSwitchRow {
                    title: "Calculator"
                    subtitle: "Start with =, like =1920*0.15"
                    checked: root.general.launcherCalc ?? true
                    onToggled: on => root.patchGeneral({ launcherCalc: on })
                }

                StageSwitchRow {
                    title: "Run commands"
                    subtitle: "Start with >"
                    checked: root.general.launcherRun ?? true
                    onToggled: on => root.patchGeneral({ launcherRun: on })
                }

                StageSwitchRow {
                    title: "Emoji"
                    subtitle: "Start with :, like :rocket"
                    checked: root.general.launcherEmoji ?? true
                    onToggled: on => root.patchGeneral({ launcherEmoji: on })
                }

                StageSwitchRow {
                    title: "Open windows"
                    subtitle: "Start with w and a space"
                    checked: root.general.launcherWindows ?? true
                    onToggled: on => root.patchGeneral({ launcherWindows: on })
                }

                StageHeading {
                    visible: root.launcherCentred
                    text: "Centre window"
                }

                StageSwitchRow {
                    visible: root.launcherCentred
                    title: "Match the bar's corners"
                    checked: root.launcherMatched
                    onToggled: on => root.patchGeneral({ launcherRadius: on ? -1 : Math.min(40, Math.round(ServiceLauncher.radius)) })
                }

                StageLevelRow {
                    visible: root.launcherCentred
                    locked: root.launcherMatched
                    title: "Corner radius"
                    from: 0
                    to: 40
                    step: 2
                    current: Math.min(40, ServiceLauncher.radius)
                    format: v => Math.round(v) + " px"
                    onCommitted: v => root.patchGeneral({ launcherRadius: Math.round(v) })
                }
            }
        }

        StageLazy {
            stageId: "dashboard"

            StagePage {
                stageId: "dashboard"
                title: "Dashboard"

                StageSwitchRow {
                    icon: "wallpaper"
                    title: "Wallpaper window"
                    subtitle: "Your wallpaper fills the panel, with the clock placed to suit it"
                    checked: root.general.dashWindow ?? true
                    onToggled: on => root.patchGeneral({ dashWindow: on })
                }

                StageDropdownRow {
                    visible: root.general.dashWindow ?? true
                    icon: "schedule"
                    title: "Clock in the picture"
                    subtitle: "Automatic picks the spot for each wallpaper"
                    readonly property var spots: ({ auto: "Automatic", line: "One line", left: "Stacked left", center: "Stacked centre", right: "Stacked right" })
                    options: Object.values(spots)
                    current: spots[root.general.dashClock ?? "auto"] ?? spots.auto
                    dropdownWidth: 160
                    onPicked: name => root.patchGeneral({ dashClock: Object.keys(spots).find(k => spots[k] === name) ?? "auto" })
                }

                StageSwitchRow {
                    icon: "account_circle"
                    title: "Profile and date"
                    checked: root.general.dashProfile ?? true
                    onToggled: on => root.patchGeneral({ dashProfile: on })
                }

                StageSwitchRow {
                    icon: "toggle_on"
                    title: "Quick toggles"
                    subtitle: "Wi-Fi, Bluetooth, silence, stay awake and more"
                    checked: root.general.dashToggles ?? true
                    onToggled: on => root.patchGeneral({ dashToggles: on })
                }

                StageSwitchRow {
                    icon: "tune"
                    title: "Volume and brightness"
                    checked: root.general.dashSliders ?? true
                    onToggled: on => root.patchGeneral({ dashSliders: on })
                }

                StageSwitchRow {
                    icon: "music_note"
                    title: "Media"
                    subtitle: "What is playing, with its controls"
                    checked: root.general.dashMedia ?? true
                    onToggled: on => root.patchGeneral({ dashMedia: on })
                }

                StageSwitchRow {
                    icon: "monitoring"
                    title: "System stats"
                    subtitle: "CPU, memory, GPU and disk"
                    checked: root.general.dashStats ?? true
                    onToggled: on => root.patchGeneral({ dashStats: on })
                }
            }
        }

        StageLazy {
            stageId: "readingFilter"

            StagePage {
                stageId: "readingFilter"
                title: "Reading filter"

                StageCard {
                    first: true
                    icon: "eyeglasses"
                    title: "Reading filter"
                    subtitle: root.readingOn ? ServiceReading.filterName + " on every app" : "Warm, sepia or e-ink colours for long reading"
                    switchable: true
                    checked: root.readingOn
                    onToggled: on => Features.set("reading", on)
                }

                StageGap { slim: true }

                StageChoiceRow {
                    title: "Filter"
                    subtitle: (ServiceReading.filters.find(f => f.id === ServiceReading.filter)?.blurb ?? "") + (root.readingOn ? "" : ". Picking one turns it on")
                    options: ServiceReading.filters.map(f => ({ value: f.id, label: f.name }))
                    current: ServiceReading.filter
                    onPicked: v => ServiceReading.choose(v)
                }

                Repeater {
                    model: ServiceReading.filters.find(f => f.id === ServiceReading.filter)?.params ?? []

                    StageLevelRow {
                        id: knobRow
                        required property var modelData
                        locked: !root.readingOn
                        title: knobRow.modelData.label
                        from: knobRow.modelData.min
                        to: knobRow.modelData.max
                        step: knobRow.modelData.step
                        current: ServiceReading.value(knobRow.modelData.key)
                        format: v => ServiceReading.format(knobRow.modelData.key, v)
                        onMoved: v => ServiceReading.setParam(knobRow.modelData.key, v)
                    }
                }
            }
        }

        StageLazy {
            stageId: "focusTimer"

            StagePage {
                stageId: "focusTimer"
                title: "Focus timer"

                StageSpinRow {
                    title: "Focus"
                    from: 5
                    to: 90
                    step: 5
                    suffix: " min"
                    current: ServiceFocus.focusMin
                    onStepped: v => root.patchGeneral({ focusMinutes: v })
                }

                StageSpinRow {
                    title: "Short break"
                    from: 1
                    to: 30
                    suffix: " min"
                    current: ServiceFocus.shortMin
                    onStepped: v => root.patchGeneral({ focusShortBreak: v })
                }

                StageSpinRow {
                    title: "Long break"
                    from: 5
                    to: 45
                    step: 5
                    suffix: " min"
                    current: ServiceFocus.longMin
                    onStepped: v => root.patchGeneral({ focusLongBreak: v })
                }

                StageSpinRow {
                    title: "Long break after"
                    subtitle: "Focus sessions in a round"
                    from: 2
                    to: 8
                    current: ServiceFocus.rounds
                    onStepped: v => root.patchGeneral({ focusRounds: v })
                }

                StageNote {
                    icon: "timer"
                    content: "New lengths apply from the next session or break."
                }
            }
        }

        StageLazy {
            stageId: "smartLight"

            StagePage {
                stageId: "smartLight"
                title: "Smart light"

                StageHeading { text: "In Theme mode"; Layout.topMargin: 0 }

                StageChoiceRow {
                    title: "Colour to follow"
                    subtitle: "Cycle moves through all three"
                    options: [{ value: "primary", label: "Primary" }, { value: "secondary", label: "Secondary" },
                              { value: "tertiary", label: "Tertiary" }, { value: "cycle", label: "Cycle" }]
                    current: ServiceWiz.themeRole
                    onPicked: v => {
                        if (ServiceWiz.mode === "theme" && ServiceWiz.on)
                            ServiceWiz.setThemeRole(v)
                        else
                            ServiceWiz.saveWiz({ themeRole: v })
                    }
                }

                StageSwitchRow {
                    title: "Boost colour"
                    subtitle: "Theme colours are soft and look almost white on a bulb"
                    checked: ServiceWiz.boost
                    onToggled: on => ServiceWiz.saveWiz({ boost: on })
                }

                StageSwitchRow {
                    title: "Change with the wallpaper"
                    subtitle: "Sends the new colour when the palette changes"
                    checked: ServiceWiz.follow
                    onToggled: on => ServiceWiz.saveWiz({ follow: on })
                }

                StageHeading { text: "In Music mode" }

                StageChoiceRow {
                    title: "Style"
                    options: [{ value: "pulse", label: "Pulse" }, { value: "spectrum", label: "Spectrum" }, { value: "theme", label: "Theme beat" }]
                    current: ServiceWiz.musicStyle
                    onPicked: v => ServiceWiz.saveWiz({ musicStyle: v })
                }

                StageLevelRow {
                    title: "Sensitivity"
                    current: ServiceWiz.sensitivity
                    format: v => Math.round(v * 100) + "%"
                    onCommitted: v => ServiceWiz.saveWiz({ sensitivity: v })
                }
            }
        }

        StageLazy {
            stageId: "weather"

            StagePage {
                stageId: "weather"
                title: "Weather"

                StageDropdownRow {
                    title: "Update every"
                    subtitle: Features.weather && ServiceWeather.lastUpdated ? "Last updated " + Qt.formatTime(ServiceWeather.lastUpdated, "h:mm AP") : "At least 5 minutes"
                    options: [5, 15, 30, 60].map(m => m + " min")
                    current: root.refresh + " min"
                    dropdownWidth: 160
                    onPicked: name => root.patch({ refreshInterval: parseInt(name) })
                }

                StageSwitchRow {
                    title: "Weather panel"
                    subtitle: "Clicking the temperature in the bar opens the weather panel"
                    checked: SettingsConfig.general.barWeatherPanel ?? true
                    onToggled: on => SettingsConfig.general = Object.assign({}, SettingsConfig.general, { barWeatherPanel: on })
                }
            }
        }

        StageLazy {
            stageId: "calendars"

            StagePage {
                stageId: "calendars"
                title: "Add a calendar"

                StageFieldRow {
                    id: addField

                    function add() {
                        const err = ServiceEvents.addFeed(addField.typed)
                        root.addError = err
                        if (err !== "")
                            return
                        addField.clear()
                        stages.back()
                    }

                    title: "Calendar link"
                    subtitle: root.addError !== "" ? root.addError : "Paste its iCal or webcal:// link"
                    fieldIcon: "link"
                    fieldWidth: 240
                    placeholder: "https://…/basic.ics"
                    onTypedChanged: root.addError = ""
                    onAccepted: addField.add()

                    M3Button {
                        label: "Add"
                        enabled: addField.typed.trim() !== ""
                        onClicked: addField.add()
                    }
                }

                StageNote {
                    icon: "link"
                    title: "Where to find the link"
                    points: [
                        { lead: "Google", text: "Settings → your calendar → Integrate calendar → Secret address in iCal format." },
                        { lead: "Outlook", text: "Settings → Calendar → Shared calendars → Publish a calendar → ICS." },
                        { lead: "iCloud", text: "Share the calendar as a Public Calendar and copy its webcal:// link." },
                        { lead: "Keep the link private", text: "Anyone who has it can read the calendar." }
                    ]
                }

                StageNote {
                    icon: "event_repeat"
                    content: "Events refresh every 15 minutes and show in the Day sheet, Weeks and Shapes calendar panels and on the dashboard."
                }
            }
        }

        StageLazy {
            stageId: "calendar"

            StagePage {
                stageId: "calendar"
                title: root.editFeed ? ServiceEvents.nameOf(root.editFeed) : "Calendar"

                StageFieldRow {
                    title: "Name"
                    subtitle: "Leave empty to use the calendar's own name"
                    text: root.editFeed?.name ?? ""
                    placeholder: root.editFeed ? (ServiceEvents.info[root.editUrl]?.name || ServiceEvents.hostOf(root.editUrl)) : ""
                    allowEmpty: true
                    onSubmitted: t => ServiceEvents.setFeed(root.editUrl, { name: t })
                }

                StageSwitchRow {
                    title: "Show events"
                    subtitle: "In the calendar panel and on the dashboard"
                    checked: root.editFeed?.on ?? false
                    onToggled: on => ServiceEvents.setFeed(root.editUrl, { on: on })
                }

                StageGap {}

                StageInfoRow {
                    title: "Status"
                    value: root.feedStatus(root.editFeed)
                }

                StageInfoRow {
                    title: "Link"
                    value: root.editUrl
                }

                StageGap {}

                StageRow {
                    icon: "delete"
                    danger: true
                    clickable: true
                    title: root.armedRemove === root.editUrl ? "Click again to remove" : "Remove this calendar"
                    subtitle: "You'll need the link to add it back"
                    onClicked: {
                        const url = root.editUrl
                        if (root.armedRemove !== url) {
                            root.armedRemove = url
                            disarmRemove.restart()
                            return
                        }
                        root.armedRemove = ""
                        stages.back()
                        ServiceEvents.removeFeed(url)
                    }
                }
            }
        }

        StageLazy {
            stageId: "location"

            StagePage {
                stageId: "location"
                title: "Location"

                StageDropdownRow {
                    title: "Find my location by"
                    subtitle: root.weather.locationMode === "file"
                        ? "Reads coordinates another app keeps up to date"
                        : "A place you type in"
                    options: ["City or coordinates", "Coordinates file"]
                    current: root.weather.locationMode === "file" ? "Coordinates file" : "City or coordinates"
                    dropdownWidth: 210
                    onPicked: name => root.patch({ locationMode: name === "Coordinates file" ? "file" : "city" })
                }

                StageFieldRow {
                    visible: root.weather.locationMode !== "file"
                    title: "City"
                    subtitle: "A name, a name with its state or country (Springfield, Illinois), or coordinates (51.5, -0.1)"
                    fieldIcon: "location_on"
                    text: root.weather.location ?? ""
                    placeholder: "City"
                    onSubmitted: t => root.patch({ location: t.trim() })
                }

                StageFieldRow {
                    visible: root.weather.locationMode === "file"
                    title: "Coordinates file"
                    subtitle: "Holds \"latitude longitude\", optionally followed by a place name, or JSON with lat and lon"
                    fieldIcon: "folder"
                    text: root.weather.geoFile ?? ""
                    placeholder: "~/.cache/quickshell/geo"
                    allowEmpty: true
                    onSubmitted: t => root.patch({ geoFile: t.trim() })
                }

                StageNote {
                    icon: root.weather.locationMode === "file" ? "sync" : ServiceWeather.located && !ServiceWeather.notFound ? "partly_cloudy_day" : "info"
                    content: root.weather.locationMode === "file"
                        ? "Weather refreshes as soon as the file changes. If it is missing or unreadable, your timezone city is used."
                        : !ServiceWeather.located ? "The bar, widgets and panels have no weather until you set a place."
                        : ServiceWeather.notFound ? "Nothing matches “" + ServiceWeather.location + "”. Check the spelling or add its country."
                        : ServiceWeather.currentCondition ? "Showing " + ServiceWeather.cityName + ", " + ServiceWeather.temperature + " right now."
                        : ServiceWeather.hasError ? "Can't get the weather right now. Nebula tries again every 2 minutes."
                        : "Getting the weather."
                }
            }
        }

        StageLazy {
            stageId: "screenshots"

            StagePage {
                stageId: "screenshots"
                title: "Screenshots"

                StageSwitchRow {
                    title: "Adjust the area before capturing"
                    subtitle: "Off captures as soon as you let go of the mouse"
                    checked: root.shot.adjust === true
                    onToggled: on => root.patchShot({ adjust: on })
                }

                StageSwitchRow {
                    title: "Freeze the screen while selecting"
                    subtitle: "Area, window and text work on a still frame"
                    checked: root.shot.freeze === true
                    onToggled: on => root.patchShot({ freeze: on })
                }

                StageNavRow {
                    locked: !(root.shot.soundEnabled ?? false)
                    title: "Sound file"
                    subtitle: root.shot.soundEnabled ?? false ? "WAV only (uncompressed PCM)" : "Shutter sound is off"
                    value: root.shutterName !== "" ? root.shutterName : "Not set"
                    onClicked: root.pick(soundFilePicker)
                }
            }
        }

        StageLazy {
            stageId: "recording"

            StagePage {
                stageId: "recording"
                title: "Recording"

                PluginBuildRow {
                    plugin: "recorder"
                    name: "Screen recording"
                    unlocks: "record your screen"
                }

                StageHeading { text: "Video"; Layout.topMargin: Plugins.ready("recorder") ? 0 : 11 }

                StageDropdownRow {
                    title: "Codec"
                    subtitle: "Video encoding format"
                    options: ["libx264", "libx265", "libvpx-vp9", "h264_vaapi", "av1_vaapi"]
                    current: root.rec.codec ?? ""
                    onPicked: name => root.patchRec({ codec: name })
                }

                StageChoiceRow {
                    title: "Container"
                    subtitle: "Output file format"
                    options: ["mp4", "mkv", "webm"].map(v => ({ value: v, label: v.toUpperCase() }))
                    current: root.rec.muxer ?? ""
                    onPicked: v => root.patchRec({ muxer: v })
                }

                StageSpinRow {
                    title: "Frame rate"
                    subtitle: "Frames per second"
                    from: 10
                    to: 120
                    step: 5
                    suffix: " fps"
                    current: parseInt(root.rec.framerate ?? "30") || 30
                    onStepped: v => root.patchRec({ framerate: String(v) })
                }

                StageChoiceRow {
                    title: "Pixel format"
                    subtitle: "yuv420p plays everywhere"
                    options: ["yuv420p", "yuv444p", "nv12"].map(v => ({ value: v, label: v }))
                    current: root.rec.pixelFormat ?? ""
                    onPicked: v => root.patchRec({ pixelFormat: v })
                }

                StageHeading { text: "Audio" }

                StageChoiceRow {
                    locked: !root.audioOn
                    title: "Source"
                    subtitle: "What audio to capture"
                    options: [{ value: "mic", label: "Mic", icon: "mic" }, { value: "system", label: "System", icon: "speaker" }, { value: "both", label: "Both", icon: "merge" }]
                    current: root.rec.audioSource ?? "mic"
                    onPicked: v => root.patchRec({ audioSource: v })
                }

                StageDropdownRow {
                    locked: !root.audioOn
                    title: "Codec"
                    subtitle: "Audio encoding format"
                    options: ["aac", "opus", "libmp3lame", "flac"]
                    current: root.rec.audioCodec ?? ""
                    onPicked: name => root.patchRec({ audioCodec: name })
                }

                StageDropdownRow {
                    locked: !root.audioOn
                    title: "Bitrate"
                    subtitle: "Quality against file size"
                    options: ["64k", "96k", "128k", "192k", "256k"]
                    current: root.rec.audioBitrate ?? ""
                    onPicked: name => root.patchRec({ audioBitrate: name })
                }

                StageChoiceRow {
                    locked: !root.audioOn
                    title: "Sample rate"
                    subtitle: "Audio samples per second"
                    options: ["44100", "48000", "96000"].map(v => ({ value: v, label: (Number(v) / 1000) + " kHz" }))
                    current: root.rec.audioSampleRate ?? ""
                    onPicked: v => root.patchRec({ audioSampleRate: v })
                }
            }
        }
    }
}
