import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

StageLazy {
    id: wm

    property bool full: false

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool genieOpenOn: wm.general.genieOpen ?? true
    readonly property bool genieCloseOn: wm.general.genieClose ?? true
    readonly property int genieOpenMs: wm.general.genieOpenMs ?? 520
    readonly property int genieCloseMs: wm.general.genieCloseMs ?? 360
    readonly property bool genieWsOn: wm.general.genieWorkspace ?? true
    readonly property string genieWsStyle: ServiceGenie.workspaceStyle

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    stageId: "windowMotion"

    StagePage {
        stageId: wm.stageId
        title: "Window motion"

        WindowMotionCard {
            first: true
            compact: !wm.full
        }

        PluginBuildRow {
            plugin: "motion"
            name: "Window motion"
            unlocks: "unlock the switch"
        }

        StageHeading { text: "Opening" }

        StageSwitchRow {
            locked: !Features.genie
            title: "Dock icon reacts"
            subtitle: ServiceGenie.inPlace ? "The icon dips and hops when it launches an app" : "The icon dips and hops when it launches an app and bounces when a window lands back in it"
            checked: wm.general.genieIconReact ?? true
            onToggled: on => wm.patchGeneral({ genieIconReact: on })
        }

        StageSwitchRow {
            locked: !Features.genie
            title: ServiceGenie.inPlace ? "Animate opening" : "Open from the dock"
            subtitle: ServiceGenie.inPlace ? "New windows split into view in their own place" : "Apps you start from the dock come out of their icon"
            checked: wm.genieOpenOn
            onToggled: on => wm.patchGeneral({ genieOpen: on })
        }

        StageSwitchRow {
            visible: !ServiceGenie.inPlace
            locked: !(Features.genie && wm.genieOpenOn)
            title: "Tiled windows rise from the dock"
            subtitle: "New tiled windows opened any other way come out of their dock icon"
            checked: wm.general.genieTiled ?? true
            onToggled: on => wm.patchGeneral({ genieTiled: on })
        }

        StageLevelRow {
            locked: !(Features.genie && wm.genieOpenOn)
            title: "Opening time"
            subtitle: "How long a window takes to open"
            from: 200
            to: 1500
            step: 50
            current: wm.genieOpenMs
            format: v => Math.round(v) + " ms"
            onCommitted: v => wm.patchGeneral({ genieOpenMs: Math.round(v) })
        }

        StageHeading { text: "Workspaces and moves" }

        StageSwitchRow {
            locked: !Features.genie
            title: "Workspace switch"
            subtitle: "Animate changing workspace in the workspace style"
            checked: wm.genieWsOn
            onToggled: on => wm.patchGeneral({ genieWorkspace: on })
        }

        StageLevelRow {
            locked: !(Features.genie && wm.genieWsOn)
            title: "Switch time"
            subtitle: wm.genieWsStyle === "dot" ? "How long each window takes; new windows start a third of the way in" : "How long the whole switch takes"
            from: 200
            to: 1500
            step: 50
            current: wm.general.genieWorkspaceMs ?? 500
            format: v => Math.round(v) + " ms"
            onCommitted: v => wm.patchGeneral({ genieWorkspaceMs: Math.round(v) })
        }

        StageSwitchRow {
            visible: wm.genieWsStyle === "glide"
            locked: !(Features.genie && wm.genieWsOn)
            title: "Lean in flight"
            subtitle: "Windows tilt away and shrink a little while they travel"
            checked: wm.general.genieGlideLean ?? true
            onToggled: on => wm.patchGeneral({ genieGlideLean: on })
        }

        StageLevelRow {
            visible: wm.genieWsStyle === "carousel"
            locked: !(Features.genie && wm.genieWsOn)
            title: "Zoom out"
            subtitle: "How far the desktop pulls back mid-switch"
            from: 10
            to: 45
            step: 1
            current: wm.general.genieCarouselZoom ?? 27
            format: v => Math.round(v) + "%"
            onCommitted: v => wm.patchGeneral({ genieCarouselZoom: Math.round(v) })
        }

        StageSwitchRow {
            visible: wm.genieWsStyle === "carousel"
            locked: !(Features.genie && wm.genieWsOn)
            title: "Workspace cards"
            subtitle: "Show a card and the workspace name behind each workspace while zoomed out"
            checked: wm.general.genieCarouselCards ?? true
            onToggled: on => wm.patchGeneral({ genieCarouselCards: on })
        }

        StageSwitchRow {
            locked: !Features.genie
            title: "Window moves"
            subtitle: "Animate tiled windows that swap or move in the move style"
            checked: wm.general.genieMove ?? true
            onToggled: on => wm.patchGeneral({ genieMove: on })
        }

        StageLevelRow {
            locked: !(Features.genie && (wm.general.genieMove ?? true))
            title: "Move time"
            subtitle: "How long a window takes to reach its new tile"
            from: 150
            to: 1500
            step: 50
            current: wm.general.genieMoveMs ?? 450
            format: v => Math.round(v) + " ms"
            onCommitted: v => wm.patchGeneral({ genieMoveMs: Math.round(v) })
        }

        StageHeading { text: "Minimize" }

        StageSwitchRow {
            locked: !Features.genie
            title: ServiceGenie.inPlace ? "Animate minimizing" : "Minimize into the dock"
            subtitle: ServiceGenie.inPlace ? "Minimized windows split away where they are and come back when you click their dock icon" : "Minimized windows go into their dock icon and come back out when you click it"
            checked: wm.general.genieMinimize ?? true
            onToggled: on => wm.patchGeneral({ genieMinimize: on })
        }

        StageSwitchRow {
            locked: !Features.genie
            title: "Click a focused app to minimize it"
            subtitle: "Clicking the dock icon of the window you're using hides it, like a taskbar"
            checked: wm.general.genieClickMinimize ?? true
            onToggled: on => wm.patchGeneral({ genieClickMinimize: on })
        }

        StageNote {
            icon: "keyboard"
            title: "Minimize with a shortcut"
            content: "Bind a key to quickshell:minimize, for example hl.bind(\"SUPER + M\", hl.dsp.global(\"quickshell:minimize\"))."
        }

        StageHeading { text: "Overview and Zero-G" }

        StageSwitchRow {
            locked: !Features.genie
            title: "Fly windows into the overview"
            subtitle: "Your windows shrink into the overview's preview when it opens and fly back out when it closes"
            checked: wm.general.genieOverview ?? false
            onToggled: on => wm.patchGeneral({ genieOverview: on })
        }

        StageSwitchRow {
            locked: !Features.genie
            title: "Step windows back in Zero-G"
            subtitle: "Windows shrink toward the middle and dim while you edit the bar, dock and widgets"
            checked: wm.general.genieRecede ?? true
            onToggled: on => wm.patchGeneral({ genieRecede: on })
        }

        StageHeading { text: "Closing" }

        StageSwitchRow {
            locked: !Features.genie
            title: "Close into the dock"
            subtitle: "Closing an app's window sends it back into its dock icon"
            checked: wm.genieCloseOn
            onToggled: on => wm.patchGeneral({ genieClose: on })
        }

        StageLevelRow {
            locked: !(Features.genie && wm.genieCloseOn)
            title: "Closing time"
            subtitle: "How long a window takes to close"
            from: 200
            to: 1500
            step: 50
            current: wm.genieCloseMs
            format: v => Math.round(v) + " ms"
            onCommitted: v => wm.patchGeneral({ genieCloseMs: Math.round(v) })
        }
    }
}
