pragma Singleton

import Quickshell
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    Component.onCompleted: {
        EditSession.namers.widget = key => {
            const f = root.familyFor(key)
            return f ? (f.items.length > 1 ? f.section : f.items[0].label) : key
        }
        EditSession.namers.widgetShow = show => {
            for (const sec of root.catalog) {
                const it = sec.items.find(i => i.show === show)
                if (it)
                    return sec.items.filter(i => i.show === show).length > 1 ? sec.section : it.label
            }
            return show.replace(/^show/, "")
        }
        EditSession.searchers.widgets = q => {
            let n = 0
            for (const sec of root.catalog)
                for (const it of sec.items)
                    if (it.label.toLowerCase().indexOf(q) >= 0 || sec.section.toLowerCase().indexOf(q) >= 0)
                        n++
            return n
        }
    }

    readonly property Component cProfileBadge:   Component { ProfileBadgeWidget   { preview: true } }
    readonly property Component cProfileDay:     Component { ProfileDayWidget     { preview: true } }
    readonly property Component cProfileStatus:  Component { ProfileStatusWidget  { preview: true } }
    readonly property Component cProfileMachine: Component { ProfileMachineWidget { preview: true } }
    readonly property Component cProfileShape:   Component { ProfileShapeWidget   { preview: true } }
    readonly property Component cProfileRings:   Component { ProfileRingsWidget   { preview: true } }
    readonly property Component cPhotoFrame:    Component { PhotoFrameWidget       { preview: true } }
    readonly property Component cClockVeil:      Component { ClockVeil      { preview: true } }
    readonly property Component cClockBloom:     Component { ClockBloom     { preview: true } }
    readonly property Component cClockOrbit:     Component { ClockOrbit     { preview: true } }
    readonly property Component cClockScript:    Component { ClockScript    { preview: true } }
    readonly property Component cClockStack:     Component { ClockStack     { preview: true } }
    readonly property Component cClockCondensed: Component { ClockCondensed { preview: true } }
    readonly property Component cClockDisplay:   Component { ClockDisplay   { preview: true } }
    readonly property Component cClockStretch:   Component { ClockStretch   { preview: true } }
    readonly property Component cAnalogClassic: Component { AnalogClockClassic     { preview: true } }
    readonly property Component cAnalogMinimal: Component { AnalogClockMinimal     { preview: true } }
    readonly property Component cAnalogShape:   Component { AnalogClockShape       { preview: true } }
    readonly property Component cAnalogCapsule: Component { AnalogClockCapsule     { preview: true } }
    readonly property Component cWeatherHourly: Component { WeatherHourlyWidget    { preview: true } }
    readonly property Component cWeatherPoster:   Component { WeatherPosterWidget   { preview: true } }
    readonly property Component cWeatherTileHourly: Component { WeatherTileHourly { preview: true } }
    readonly property Component cWeatherToolbar: Component { WeatherToolbarWidget { preview: true } }
    readonly property Component cWeatherRange: Component { WeatherRangeWidget { preview: true } }
    readonly property Component cWeatherHiLo: Component { WeatherHiLoWidget { preview: true } }
    readonly property Component cWeatherDaylight: Component { WeatherDaylightWidget { preview: true } }
    readonly property Component cWeatherTonight: Component { WeatherTonightWidget { preview: true } }
    readonly property Component cWeatherSlots: Component { WeatherSlotsWidget { preview: true } }
    readonly property Component cWeatherDayParts: Component { WeatherDayPartsWidget { preview: true } }
    readonly property Component cCalendarToolbar: Component { CalendarToolbarWidget { preview: true } }
    readonly property Component cCalendarShape: Component { CalendarShapeWidget { preview: true } }
    readonly property Component cCalendarFlip: Component { CalendarFlipWidget { preview: true } }
    readonly property Component cCalendarYearBar: Component { CalendarYearBarWidget { preview: true } }
    readonly property Component cCalendarMonth: Component { CalendarMonthWidget { preview: true } }
    readonly property Component cCalendarWeek: Component { CalendarWeekWidget { preview: true } }
    readonly property Component cCalendarCountdown: Component { CalendarCountdownWidget { preview: true } }
    readonly property Component cCalendarMonthRing: Component { CalendarMonthRingWidget { preview: true } }
    readonly property Component cClaudeCode:    Component { ClaudeCodeWidget       { preview: true } }
    readonly property Component cYearAgo: Component { YearAgoWidget { preview: true } }
    readonly property Component cPhone: Component { PhoneWidget { preview: true } }
    readonly property Component cCountdowns: Component { CountdownsWidget { preview: true } }
    readonly property Component cMusicExpressive: Component { MusicExpressiveWidget { preview: true } }
    readonly property Component cMusicTicket: Component { MusicTicketWidget { preview: true } }
    readonly property Component cMusicSplit: Component { MusicSplitWidget { preview: true } }
    readonly property Component cMusicDisc: Component { MusicDiscWidget { preview: true } }
    readonly property Component cMusicDeck: Component { MusicDeckWidget { preview: true } }
    readonly property Component cMusicRail: Component { MusicRailWidget { preview: true } }
    readonly property Component cMusicPulse: Component { MusicPulseWidget { preview: true } }
    readonly property Component cClusterListening: Component { ClusterListeningWidget { preview: true } }
    readonly property Component cStickyNote:    Component { StickyNoteWidget       { preview: true } }
    readonly property Component cPomodoro:      Component { PomodoroWidget         { preview: true } }
    readonly property Component cWorldClock:    Component { WorldClockWidget       { preview: true } }
    readonly property Component cHeadlines:     Component { HeadlinesWidget        { preview: true } }
    readonly property Component cWordOfDay:     Component { WordOfDayWidget        { preview: true } }
    readonly property Component cSysPulse:      Component { SystemMonitorPulse     { preview: true } }
    readonly property Component cSysChrono: Component { SysChronoWidget { preview: true } }
    readonly property Component cSysToolbar: Component { SysToolbarWidget { preview: true } }
    readonly property Component cSysRing: Component { SysRingWidget { preview: true } }
    readonly property Component cSysDuo: Component { SysDuoWidget { preview: true } }
    readonly property Component cSysCells: Component { SysCellsWidget { preview: true } }
    readonly property Component cSysTabs: Component { SysTabsWidget { preview: true } }
    readonly property Component cSysDisk: Component { SysDiskWidget { preview: true } }
    readonly property Component cSysNetPair: Component { SysNetPairWidget { preview: true } }
    readonly property Component cSysStack: Component { SysStackWidget { preview: true } }
    readonly property Component cSysTemp: Component { SysTempWidget { preview: true } }
    readonly property Component cSysTimeline: Component { SysTimelineWidget { preview: true } }
    readonly property Component cSysNetMirror: Component { SysNetMirrorWidget { preview: true } }
    readonly property Component cSysDiskSplit: Component { SysDiskSplitWidget { preview: true } }
    readonly property Component cSysMixer: Component { SysMixerWidget { preview: true } }
    readonly property Component cSysHeat: Component { SysHeatWidget { preview: true } }
    readonly property Component cSysPoster: Component { SysPosterWidget { preview: true } }
    readonly property Component cSysGauge: Component { SysGaugeWidget { preview: true } }
    readonly property Component cSysBubbles: Component { SysBubblesWidget { preview: true } }
    readonly property Component cSysTopApps: Component { SysTopAppsWidget { preview: true } }

    // show      — the SettingsConfig.widgets key that turns the family on
    // styleKey  — the key holding which variant is active (omitted if only one)
    // style     — this card's variant value
    // def       — the family's default variant, for the ?? fallback
    readonly property var catalog: root.allCatalog
        .map(sec => Object.assign({}, sec, { items: sec.items.filter(i => Features.widgetOn(i.show)) }))
        .filter(sec => sec.items.length > 0)

    readonly property var allCatalog: [
        { section: "Personal", icon: "person", items: [
            { label: "Badge", key: "profileBadge", comp: root.cProfileBadge, show: "showProfileBadge" },
            { label: "Your day", key: "profileDay", comp: root.cProfileDay, show: "showProfileDay" },
            { label: "Status", key: "profileStatus", comp: root.cProfileStatus, show: "showProfileStatus" },
            { label: "Machine", key: "profileMachine", comp: root.cProfileMachine, show: "showProfileMachine" },
            { label: "Shape", key: "profileShape", comp: root.cProfileShape, show: "showProfileShape" },
            { label: "Rings", key: "profileRings", comp: root.cProfileRings, show: "showProfileRings" },
            { label: "Photo Frame", key: "photoFrame", comp: root.cPhotoFrame, show: "showPhotoFrame" },
            { label: "A year ago", key: "yearAgo", comp: root.cYearAgo, show: "showYearAgo" },
            { label: "Phone", key: "phone", comp: root.cPhone, show: "showPhone" },
            { label: "Countdowns", key: "countdowns", comp: root.cCountdowns, show: "showCountdowns" }
        ]},
        { section: "Clusters", icon: "dashboard", items: [
            { label: "Listening", key: "clusterListening", comp: root.cClusterListening, show: "showClusterListening" }
        ]},
        { section: "Music", icon: "music_note", items: [
            { label: "Expressive", key: "musicExpressive", comp: root.cMusicExpressive, show: "showMusicExpressive" },
            { label: "Ticket", key: "musicTicket", comp: root.cMusicTicket, show: "showMusicTicket" },
            { label: "Split", key: "musicSplit", comp: root.cMusicSplit, show: "showMusicSplit" },
            { label: "Morph Disc", key: "musicDisc", comp: root.cMusicDisc, show: "showMusicDisc" },
            { label: "Button Deck", key: "musicDeck", comp: root.cMusicDeck, show: "showMusicDeck" },
            { label: "Rail", key: "musicRail", comp: root.cMusicRail, show: "showMusicRail" },
            { label: "Pulse", key: "musicPulse", comp: root.cMusicPulse, show: "showMusicPulse" }
        ]},
        { section: "Digital Clock", icon: "schedule", items: [
            { label: "Veil",      key: "clock", comp: root.cClockVeil,      show: "showClock", styleKey: "digitalClockStyle", style: "veil",      def: "veil" },
            { label: "Bloom",     key: "clock", comp: root.cClockBloom,     show: "showClock", styleKey: "digitalClockStyle", style: "bloom",     def: "veil" },
            { label: "Orbit",     key: "clock", comp: root.cClockOrbit,     show: "showClock", styleKey: "digitalClockStyle", style: "orbit",     def: "veil" },
            { label: "Script",    key: "clock", comp: root.cClockScript,    show: "showClock", styleKey: "digitalClockStyle", style: "script",    def: "veil" },
            { label: "Stack",     key: "clock", comp: root.cClockStack,     show: "showClock", styleKey: "digitalClockStyle", style: "stack",     def: "veil" },
            { label: "Condensed", key: "clock", comp: root.cClockCondensed, show: "showClock", styleKey: "digitalClockStyle", style: "condensed", def: "veil" },
            { label: "Display",   key: "clock", comp: root.cClockDisplay,   show: "showClock", styleKey: "digitalClockStyle", style: "display",   def: "veil" },
            { label: "Stretch",   key: "clock", comp: root.cClockStretch,   show: "showClock", styleKey: "digitalClockStyle", style: "stretch",   def: "veil" }
        ]},
        { section: "Analog Clock", icon: "watch", items: [
            { label: "Classic", key: "analogClock", comp: root.cAnalogClassic, show: "showAnalogClock", styleKey: "analogClockStyle", style: "classic", def: "classic" },
            { label: "Minimal", key: "analogClock", comp: root.cAnalogMinimal, show: "showAnalogClock", styleKey: "analogClockStyle", style: "minimal", def: "classic" },
            { label: "Shape",   key: "analogClock", comp: root.cAnalogShape,   show: "showAnalogClock", styleKey: "analogClockStyle", style: "shape",   def: "classic" },
            { label: "Capsules", key: "analogClock", comp: root.cAnalogCapsule, show: "showAnalogClock", styleKey: "analogClockStyle", style: "capsule", def: "classic" }
        ]},
        { section: "Weather", icon: "partly_cloudy_day", items: [
            { label: "Hourly",   key: "weatherHourly",    comp: root.cWeatherHourly, show: "showWeatherHourly" },
            { label: "Poster",   key: "weatherPoster",    comp: root.cWeatherPoster, show: "showWeatherPoster" },
            { label: "Tiles: hourly", key: "weatherTileHourly", comp: root.cWeatherTileHourly, show: "showWeatherTileHourly" },
            { label: "Toolbar", key: "weatherToolbar", comp: root.cWeatherToolbar, show: "showWeatherToolbar" },
            { label: "Range ring", key: "weatherRange", comp: root.cWeatherRange, show: "showWeatherRange" },
            { label: "High and low", key: "weatherHiLo", comp: root.cWeatherHiLo, show: "showWeatherHiLo" },
            { label: "Daylight", key: "weatherDaylight", comp: root.cWeatherDaylight, show: "showWeatherDaylight" },
            { label: "Tonight", key: "weatherTonight", comp: root.cWeatherTonight, show: "showWeatherTonight" },
            { label: "Now and next", key: "weatherSlots", comp: root.cWeatherSlots, show: "showWeatherSlots" },
            { label: "Day parts", key: "weatherDayParts", comp: root.cWeatherDayParts, show: "showWeatherDayParts" }
        ]},
        { section: "Calendar", icon: "calendar_month", items: [
            { label: "Toolbar", key: "calendarToolbar", comp: root.cCalendarToolbar, show: "showCalendarToolbar" },
            { label: "Shape date", key: "calendarShape", comp: root.cCalendarShape, show: "showCalendarShape" },
            { label: "Flip date", key: "calendarFlip", comp: root.cCalendarFlip, show: "showCalendarFlip" },
            { label: "Year bar", key: "calendarYearBar", comp: root.cCalendarYearBar, show: "showCalendarYearBar" },
            { label: "Month", key: "calendarMonth", comp: root.cCalendarMonth, show: "showCalendarMonth" },
            { label: "Week", key: "calendarWeek", comp: root.cCalendarWeek, show: "showCalendarWeek" },
            { label: "Countdown", key: "calendarCountdown", comp: root.cCalendarCountdown, show: "showCalendarCountdown" },
            { label: "Month ring", key: "calendarMonthRing", comp: root.cCalendarMonthRing, show: "showCalendarMonthRing" }
        ]},
        { section: "Productivity", icon: "task_alt", items: [
            { label: "Claude Code", key: "claudeCode", comp: root.cClaudeCode, show: "showClaudeCode" },
            { label: "Note",        key: "stickyNote", comp: root.cStickyNote, show: "showStickyNote" },
            { label: "Pomodoro",    key: "pomodoro",   comp: root.cPomodoro,   show: "showPomodoro" },
            { label: "Word of the day", key: "wordOfDay", comp: root.cWordOfDay, show: "showWordOfDay" },
            { label: "World Clock", key: "worldClock", comp: root.cWorldClock, show: "showWorldClock" }
        ]},
        { section: "News", icon: "newspaper", items: [
            { label: "Headlines", key: "headlines", comp: root.cHeadlines, show: "showHeadlines" }
        ]},
        { section: "System", icon: "memory", items: [
            { label: "Pulse", key: "sysMonitor", comp: root.cSysPulse, show: "showSystemMonitor" },
            { label: "Chrono", key: "sysChrono", comp: root.cSysChrono, show: "showSysChrono" },
            { label: "Toolbar", key: "sysToolbar", comp: root.cSysToolbar, show: "showSysToolbar" },
            { label: "CPU ring", key: "sysRing", comp: root.cSysRing, show: "showSysRing" },
            { label: "Memory and CPU", key: "sysDuo", comp: root.cSysDuo, show: "showSysDuo" },
            { label: "Thread cells", key: "sysCells", comp: root.cSysCells, show: "showSysCells" },
            { label: "CPU, memory, GPU", key: "sysTabs", comp: root.cSysTabs, show: "showSysTabs" },
            { label: "Disk", key: "sysDisk", comp: root.cSysDisk, show: "showSysDisk" },
            { label: "Network pair", key: "sysNetPair", comp: root.cSysNetPair, show: "showSysNetPair" },
            { label: "Load stack", key: "sysStack", comp: root.cSysStack, show: "showSysStack" },
            { label: "Temperature", key: "sysTemp", comp: root.cSysTemp, show: "showSysTemp" },
            { label: "CPU timeline", key: "sysTimeline", comp: root.cSysTimeline, show: "showSysTimeline" },
            { label: "Network mirror", key: "sysNetMirror", comp: root.cSysNetMirror, show: "showSysNetMirror" },
            { label: "Disk split", key: "sysDiskSplit", comp: root.cSysDiskSplit, show: "showSysDiskSplit" },
            { label: "Thread mixer", key: "sysMixer", comp: root.cSysMixer, show: "showSysMixer" },
            { label: "Thread heat", key: "sysHeat", comp: root.cSysHeat, show: "showSysHeat" },
            { label: "Poster", key: "sysPoster", comp: root.cSysPoster, show: "showSysPoster" },
            { label: "Temperature gauge", key: "sysGauge", comp: root.cSysGauge, show: "showSysGauge" },
            { label: "Memory bubbles", key: "sysBubbles", comp: root.cSysBubbles, show: "showSysBubbles" },
            { label: "Top apps", key: "sysTopApps", comp: root.cSysTopApps, show: "showSysTopApps" }
        ]}
    ]

    function tileSize(item) {
        let probe = null
        try {
            probe = item.comp.createObject(null)
            if (probe && probe.implicitWidth > 0 && probe.implicitHeight > 0)
                return Qt.size(probe.implicitWidth, probe.implicitHeight)
        } catch (e) {
        } finally {
            if (probe) probe.destroy()
        }
        return WidgetSizes.small
    }

    function place(item, w, h) {
        root._land(item, WidgetLayout.firstFree(w, h), w, h)
    }

    function placeAt(item, col, halfRow, w, h) {
        root._land(item, WidgetLayout.spotAt(col, halfRow, w, h), w, h)
    }

    function _land(item, p, w, h) {
        const patch = {}
        patch[item.show] = true
        if (item.styleKey) patch[item.styleKey] = item.style
        patch[item.key + "X"] = p.x
        patch[item.key + "Y"] = p.y
        patch[item.key + "W"] = WidgetSizes.cellsFor(w)
        patch[item.key + "H"] = WidgetSizes.cellsFor(h)
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function familyOn(item) {
        return SettingsConfig.widgets[item.show] ?? false
    }

    function familyFor(key) {
        for (let s = 0; s < root.catalog.length; s++) {
            const items = root.catalog[s].items.filter(i => i.key === key)
            if (items.length > 0) return { section: root.catalog[s].section, items: items }
        }
        return null
    }

    readonly property var _legacyStyles: ({
        "digitalClockStyle": { "shapes": "bloom", "stacked": "stack" }
    })

    function styleValue(item) {
        const raw = SettingsConfig.widgets[item.styleKey] ?? item.def
        const map = root._legacyStyles[item.styleKey]
        if (!map)
            return raw
        if (map[raw] !== undefined)
            return map[raw]
        const known = root.catalog.some(sec => sec.items.some(i => i.styleKey === item.styleKey && i.style === raw))
        return known ? raw : item.def
    }

    function isActive(item) {
        if (!(SettingsConfig.widgets[item.show] ?? false)) return false
        if (!item.styleKey) return true
        return root.styleValue(item) === item.style
    }

    function selectStyle(item) {
        const patch = {}
        patch[item.show] = true
        if (item.styleKey) patch[item.styleKey] = item.style
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function remove(key) {
        const family = root.familyFor(key)
        if (!family) return
        const patch = {}
        patch[family.items[0].show] = false
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function resetLayout(key) {
        const next = Object.assign({}, SettingsConfig.widgets)
        delete next[key + "X"]
        delete next[key + "Y"]
        delete next[key + "W"]
        delete next[key + "H"]
        delete next[key + "Turned"]
        SettingsConfig.widgets = next
    }
}
