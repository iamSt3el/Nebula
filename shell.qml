//@ pragma UseQApplication
//@ pragma Env QSG_ATLAS_WIDTH=512
//@ pragma Env QSG_ATLAS_HEIGHT=512
//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
//@ pragma Env QS_NO_RELOAD_POPUP=1
import Quickshell
import QtQuick
import Quickshell.Wayland
import qs.modules.components.layout
import qs.modules.components.LockScreen
import qs.modules.components.AppLauncher
import qs.modules.components.Clipboard
import qs.modules.components.Setting
import qs.modules.components.Books
import qs.modules.components.Osd
import qs.modules.components.WallpaperSelector
import qs.modules.components.MusicVis
import qs.modules.components.Widgets
import qs.modules.components.ToolsWidget
import qs.modules.components.ShutdownWindow
import qs.modules.components.Screenshot
import qs.modules.components.GameMode
import qs.modules.components.CheatSheet
import qs.modules.components.Overview
import qs.modules.components.PieMenu
import qs.modules.components.EdgeLight
import qs.modules.components.ThemeFlip
import qs.modules.components.Wallpaper
import qs.modules.components.EdgeNotes
import qs.modules.components.Tuck
import qs.modules.components.Spotlight
import qs.modules.components.WordLens
import qs.modules.customComponents
import qs.modules.services
import qs.modules.settings

ShellRoot{
    readonly property bool soundFxOn: Features.soundFx && ServiceSoundFx.enabled
    readonly property bool genieOn: Features.genie && ServiceGenie.ready
    readonly property bool ticksOn: ServiceTicks.enabled
    readonly property bool videoWallOn: ServiceVideoWall.running

    DockServices{}

    LockSelector{}

    Variants{
        model: Quickshell.screens
        delegate: Item{
            required property var modelData
            Layout{
                id: screenLayout
                screen: modelData
                visible: !ServiceGameMode.hideBar
                isPrimary: {
                    const pm = SettingsConfig.general.primaryMonitor ?? ""
                    if (pm === "") return true
                    // Failover: if the configured primary is disconnected, first screen takes over
                    const primaryExists = Quickshell.screens.some(s => s.name === pm)
                    if (!primaryExists) return modelData === Quickshell.screens[0]
                    return modelData.name === pm
                }
            }
        }
    }

    LazyLoader { active: Features.books; BooksPanel {} }
    LazyLoader { active: Features.wordLens; WordLens {} }

    AppLauncher{}
    LazyLoader { active: Features.clipboard; ClipboardPocket {} }
    SettingsPanel{}
    QuickSettings{}
    ToolsWidget{}

    Shutdown{}
    Loader{
        active: Features.visualiser && !ServiceGameMode.hideWidgets
        sourceComponent: Vis {}
    }
    


    Loader{
        active: SettingsConfig.widgets.showWidgets ?? true
        onActiveChanged: if (!active) {
            if (GlobalStates.widgetEditMode) GlobalStates.closeEdit()
            GlobalStates.widgetTextFocus = false
            GlobalStates.desktopCursorActive = false
        }
        sourceComponent: WidgetScreen{
            visible: !ServiceGameMode.hideWidgets
        }
    }

    // Game mode confirmation pill — must outlive everything else it hides
    GameModeToast{}





    // Fullscreen area selector (replaces slurp for screenshot/recording area mode)
    AreaSelectorOverlay {}

    // Live Text — hyprctl dispatch global quickshell:ocr
    LiveTextOverlay {}

    // Post-capture thumbnail with Copy / Edit / Open / Delete
    ScreenshotPreview {}

    // Delayed-capture countdown
    CaptureCountdown {}

    // Keybinding cheat sheet — hyprctl dispatch global quickshell:cheatsheet
    CheatSheet {}

    // Workspace manager with live previews — hyprctl dispatch global quickshell:overview
    Overview {}

    PieMenu {}

    EdgeLight {}
    ThemeFlip {}
    Farewell {}
    Arrival {}
    CenterPanels {}

    WallpaperLayer {}

    LazyLoader { active: Features.notes; EdgeNotes {} }

    LazyLoader { active: Features.tuck; TuckTabs {} }

    Spotlight {}

    property bool screenTimeOn: Features.screenTime && ServiceScreenTime.enabled
    property bool scenesReady: Features.scenes && ServiceScenes.loaded
    property bool layoutsReady: ServiceLayouts.ready
    property bool updatesReady: ServiceUpdates.ready
    property bool configNoticeReady: ServiceConfigNotice.ready
    property bool readingOn: Features.reading && ServiceReading.active

    // Lock screen - responds to `loginctl lock-session`
    LockScreen {}

}
