import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: appLauncher

    property var outerCorners: null
    readonly property real contentInset: 10
    function innerCorner(c) {
        const o = appLauncher.outerCorners ? (appLauncher.outerCorners[c] ?? ServiceLauncher.radius) : ServiceLauncher.radius
        return Math.max(0, o - appLauncher.contentInset)
    }
    implicitHeight: parent.height

    signal closed

    property bool preview: false
    property int entranceDelay: 300
    property real entranceRise: 0

    onVisibleChanged: if (visible && col.visible && !appLauncher.preview) appLauncher.focusSearch()

    readonly property string mode: ServiceLauncher.mode
    readonly property bool isApps: mode === "apps"
    readonly property bool isEmoji: mode === "emoji"
    property string query: ""
    readonly property bool searching: appLauncher.query.length > 0

    property Item searchField: null
    property Item modeView: null
    readonly property Item styleItem: styleLoader.item
    readonly property var appView: appLauncher.styleItem ? appLauncher.styleItem.appView : null
    readonly property var activeView: appLauncher.isApps ? appLauncher.appView : appLauncher.modeView

    property string selectedCategory: "All"

    readonly property var _categoryMap: ({
        "AudioVideo": "Media",   "Audio": "Media",    "Video": "Media",
        "Development": "Dev",    "Education": "Education",
        "Game": "Games",         "Graphics": "Graphics",
        "Network": "Internet",   "Office": "Office",
        "Science": "Science",    "Settings": "Settings",
        "System": "System",      "Utility": "Utilities"
    })

    readonly property var _categoryIcons: ({
        "All": "apps", "Media": "play_circle", "Dev": "code", "Education": "school", "Games": "sports_esports",
        "Graphics": "brush", "Internet": "public", "Office": "description", "Science": "science",
        "Settings": "tune", "System": "settings", "Utilities": "build"
    })

    function categoryIcon(label) {
        return appLauncher._categoryIcons[label] ?? "category"
    }

    function categoryOf(app) {
        for (const c of (app?.categories ?? [])) {
            const l = appLauncher._categoryMap[c]
            if (l) return l
        }
        return ""
    }

    readonly property var availableCategories: {
        var seen = new Set()
        var result = [{ value: "All", label: "All" }]
        for (var app of ServiceApps.list) {
            for (var cat of (app.categories ?? [])) {
                var label = _categoryMap[cat]
                if (label && !seen.has(label)) {
                    seen.add(label)
                    result.push({ value: cat, label: label })
                }
            }
        }
        result.sort((a, b) => a.label === "All" ? -1 : b.label === "All" ? 1 : a.label.localeCompare(b.label))
        return result
    }

    readonly property string selectedLabel: {
        const c = appLauncher.availableCategories.find(x => x.value === appLauncher.selectedCategory)
        return c ? c.label : "All"
    }

    property var filteredApps: {
        var base = ServiceApps.filteredApps
        if (ServiceLauncher.sortMode === "used" && ServiceApps.currentSearchText.length === 0)
            base = ServiceApps.byUsage(base)
        if (selectedCategory === "All") return base
        var catKey = selectedCategory
        return base.filter(function(app) {
            return (app.categories ?? []).some(function(c) {
                return _categoryMap[c] === _categoryMap[catKey] || c === catKey
            })
        })
    }

    function usageCount(app) {
        const u = ServiceApps.usage[app?.id ?? ""]
        return u ? u.count : 0
    }

    function mostUsed(n) {
        const used = ServiceApps.byUsage(ServiceApps.list).filter(a => appLauncher.usageCount(a) > 0)
        const out = used.slice(0, n)
        for (const a of ServiceApps.pinnedApps) {
            if (out.length >= n) break
            if (out.indexOf(a) < 0) out.push(a)
        }
        return out
    }

    function favourites(n) {
        const out = Array.prototype.slice.call(ServiceApps.pinnedApps, 0, n)
        return out.length > 0 ? out : appLauncher.mostUsed(n)
    }

    function timeAgo(app) {
        const u = ServiceApps.usage[app?.id ?? ""]
        if (!u) return ""
        const m = Math.floor((Date.now() - u.last) / 60000)
        if (m < 1) return "Just now"
        if (m < 60) return m + " min ago"
        const h = Math.floor(m / 60)
        if (h < 24) return h + " h ago"
        const d = Math.floor(h / 24)
        return d === 1 ? "Yesterday" : d + " days ago"
    }

    function iconFor(app) {
        return IconUtil.getDesktopIconPath(app?.icon ?? "")
    }

    function launch(app, from) {
        if (!app) return
        if (Features.genie)
            ServiceGenie.armFrom(from, appLauncher, app.id, app)
        ServiceApps.run(app)
        appLauncher.closed()
    }

    readonly property var menuApp: ctxMenu.shown ? ctxMenu.targetApp : null

    function openMenu(item, x, y, app) {
        const p = item.mapToItem(appLauncher, x, y)
        appLauncher.showContextMenu(p.x, p.y, app)
    }

    function focusSearch() {
        if (appLauncher.searchField && !appLauncher.preview)
            appLauncher.searchField.focusInput()
    }

    function setQuery(text) {
        if (appLauncher.searchField)
            appLauncher.searchField.text = text
        appLauncher.focusSearch()
    }

    function selectCategory(value) {
        appLauncher.selectedCategory = value
        if (appLauncher.appView) appLauncher.appView.activeIndex = 0
    }

    onClosed: {
        col.visible = false
        if (appLauncher.searchField) appLauncher.searchField.text = ""
        appLauncher.query = ""
        ServiceApps.reset()
        ServiceLauncher.reset()
        if (appLauncher.appView) appLauncher.appView.activeIndex = 0
        if (appLauncher.styleItem && appLauncher.styleItem.reset) appLauncher.styleItem.reset()
        selectedCategory = "All"
    }

    function clearSearch() {
        if (appLauncher.searchField) appLauncher.searchField.text = ""
        appLauncher.query = ""
        ServiceLauncher.reset()
        ServiceApps.updateSearch("")
        appLauncher.selectedCategory = "All"
        if (appLauncher.appView) appLauncher.appView.activeIndex = 0
    }

    Component.onCompleted: {
        appLauncher.clearSearch()
        if (GlobalStates.launcherSeed !== "") {
            const seed = GlobalStates.launcherSeed
            GlobalStates.launcherSeed = ""
            Qt.callLater(function () {
                if (appLauncher.searchField) {
                    appLauncher.searchField.text = seed
                    appLauncher.searchField.cursorPosition = seed.length
                }
                appLauncher.updateQuery(seed)
            })
        }
    }

    function updateQuery(text) {
        appLauncher.query = text
        ServiceLauncher.query = text
        ServiceApps.updateSearch(ServiceLauncher.mode === "apps" ? text : "")
        if (activeView) activeView.activeIndex = 0
    }

    function activateSelected() {
        const v = appLauncher.activeView
        if (v) v.activateIndex(v.activeIndex)
    }

    function handleKey(event) {
        const view = appLauncher.activeView
        if (event.key === Qt.Key_Escape) {
            if (appLauncher.styleItem && appLauncher.styleItem.handleEscape && appLauncher.styleItem.handleEscape()) {
                event.accepted = true
            } else if (!appLauncher.isApps || appLauncher.searching) {
                appLauncher.setQuery("")
                event.accepted = true
            } else {
                appLauncher.closed()
            }
            return
        }
        if (event.key === Qt.Key_Backspace && appLauncher.searchField
                && appLauncher.searchField.cursorPosition === 0 && !appLauncher.isApps) {
            appLauncher.setQuery("")
            event.accepted = true
            return
        }
        if (!view) return
        if (view.navigate && view.navigate(event.key)) {
            event.accepted = true
            return
        }
        const cols = view.columns ?? 1
        const grid = cols > 1
        const last = (view.navCount ?? view.count) - 1
        function moveTo(i) {
            view.activeIndex = Math.max(0, Math.min(last, i))
            if (view.reveal) view.reveal(view.activeIndex)
            else view.positionViewAtIndex(view.activeIndex, GridView.Contain)
        }
        if (event.key === Qt.Key_Down) {
            moveTo(view.activeIndex + (grid ? cols : 1)); event.accepted = true
        } else if (event.key === Qt.Key_Up) {
            moveTo(view.activeIndex - (grid ? cols : 1)); event.accepted = true
        } else if (event.key === Qt.Key_Right && grid) {
            moveTo(view.activeIndex + 1); event.accepted = true
        } else if (event.key === Qt.Key_Left && grid) {
            moveTo(view.activeIndex - 1); event.accepted = true
        }
    }

    function showContextMenu(clickX, clickY, app) {
        ctxMenu.targetApp = app
        ctxMenu.open(clickX, clickY)
    }

    function replayEntrance() {
        if (col.visible || showTimer.running)
            return
        showTimer.restart()
    }

    Connections {
        target: GlobalStates
        function onLauncherPreviewChanged() {
            if (GlobalStates.launcherPreview)
                appLauncher.replayEntrance()
        }
        function onAppLauncherOpenChanged() {
            if (GlobalStates.appLauncherOpen) {
                appLauncher.clearSearch()
                appLauncher.replayEntrance()
                return
            }
            if (!appLauncher.preview) {
                showTimer.stop()
                col.visible = false
            }
        }
    }

    Item {
        id: col
        anchors.fill: parent
        anchors.margins: appLauncher.contentInset
        visible: false
        transform: Translate { id: colRise; y: 0 }

        Timer {
            id: showTimer
            interval: appLauncher.entranceDelay
            onTriggered: {
                col.visible = true
                if (appLauncher.entranceRise !== 0)
                    entranceAnim.start()
                appLauncher.focusSearch()
            }
        }

        Timer {
            id: buildTimer
            interval: 0
            onTriggered: styleLoader.active = true
        }

        Component.onCompleted: {
            showTimer.start()
            buildTimer.start()
        }

        NumberAnimation {
            id: entranceAnim
            target: colRise; property: "y"
            from: appLauncher.entranceRise; to: 0
            duration: M3Motion.spatialDuration("default")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
        }

        Loader {
            id: styleLoader
            anchors.fill: parent
            active: false
            sourceComponent: ServiceLauncher.style === "hearth" ? hearthComp : paletteComp
            onLoaded: {
                const q = appLauncher.query
                if (appLauncher.searchField) appLauncher.searchField.text = q
                appLauncher.focusSearch()
            }
        }
    }

    Component { id: hearthComp;     LauncherStyleHearth     { launcher: appLauncher } }
    Component { id: paletteComp;    LauncherStylePalette    { launcher: appLauncher } }

    M3ContextMenu {
        id: ctxMenu
        property var targetApp: null
        anchors.fill: parent
        z: 98
        menuWidth: 220
        title: ctxMenu.targetApp?.name ?? ""
        subtitle: ctxMenu.targetApp?.genericName || ctxMenu.targetApp?.comment || ""
        iconSource: IconUtil.getDesktopIconPath(ctxMenu.targetApp?.icon ?? "")
        actions: [
            { icon: "rocket_launch", tone: "primary", label: "Launch",
              run: () => {
                  const app = ctxMenu.targetApp
                  if (Features.genie)
                      ServiceGenie.armFrom(null, appLauncher, app?.id, app)
                  ServiceApps.run(app)
                  appLauncher.closed()
              } },
            { icon: "push_pin", tone: "primary",
              fill: ctxMenu.targetApp && ServiceApps.isPinned(ctxMenu.targetApp) ? 1 : 0,
              label: ctxMenu.targetApp && ServiceApps.isPinned(ctxMenu.targetApp) ? "Unpin from Dock" : "Pin to Dock",
              run: () => ServiceApps.togglePin(ctxMenu.targetApp) },
            { icon: "content_copy", label: "Copy Name",
              run: () => { Quickshell.clipboardText = ctxMenu.targetApp?.name ?? "" } }
        ]
    }
}
