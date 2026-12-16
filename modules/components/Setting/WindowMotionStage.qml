import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

StageLazy {
    id: wm

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool genieOpenOn: wm.general.genieOpen ?? true
    readonly property bool genieCloseOn: wm.general.genieClose ?? true
    readonly property int genieOpenMs: wm.general.genieOpenMs ?? 520
    readonly property int genieCloseMs: wm.general.genieCloseMs ?? 360
    readonly property bool genieWsOn: wm.general.genieWorkspace ?? true
    readonly property string genieWsStyle: ["glide", "carousel"].includes(wm.general.genieWorkspaceStyle) ? wm.general.genieWorkspaceStyle : "dot"
    readonly property bool geniePluginMissing: Features.genie && ServiceGenie.missing

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    stageId: "windowMotion"

    StagePage {
        stageId: wm.stageId
        title: "Window motion"

        StageHero {
            tone: Features.genie ? "primary" : "plain"
            icon: "auto_awesome"
            title: Features.genie ? "Window motion is on" : "Window motion is off"
            subtitle: "Windows open out of what you clicked and close back into the dock"

            M3Button {
                icon: Features.genie ? "stop" : "play_arrow"
                label: Features.genie ? "Turn off" : "Turn on"
                onClicked: Features.set("genie", !Features.genie)
            }
        }

        StageNote {
            visible: wm.geniePluginMissing
            content: "The Hyprland plugin is not installed. Build it with plugins/HyprGenie/build.sh, then turn Window motion off and on again."
        }

        StageChoiceRow {
            enabled: Features.genie
            title: "Style"
            options: [{ value: "genie", label: "Genie", icon: "water_drop" }, { value: "shape", label: "Shape morph", icon: "interests" }, { value: "handoff", label: "Handoff", icon: "open_in_full" }, { value: "beam", label: "Beam", icon: "flashlight_on" }]
            current: ServiceGenie.style
            onPicked: v => wm.patchGeneral({ genieStyle: v })
        }

        StageNote {
            visible: Features.genie
            content: ServiceGenie.style === "shape" ? "A scalloped shape leaves the icon, travels to the middle of the window's place and squares out into the window."
                : ServiceGenie.style === "handoff" ? "What you clicked grows into the window. From the launcher the whole panel becomes the app."
                : ServiceGenie.style === "beam" ? "The icon projects the window: a cone of light sweeps across and the window prints in behind the scan line."
                : "The window pours through a funnel out of the icon and back into it."
        }

        StageSwitchRow {
            enabled: Features.genie
            icon: "touch_app"
            title: "Dock icon reacts"
            subtitle: "The icon dips and hops when it launches an app and bounces when a window lands back in it"
            checked: wm.general.genieIconReact ?? true
            onToggled: on => wm.patchGeneral({ genieIconReact: on })
        }

        StageHeading { text: "Opening" }

        StageSwitchRow {
            enabled: Features.genie
            icon: "open_in_new"
            title: "Open from the dock"
            subtitle: "Apps you start from the dock come out of their icon"
            checked: wm.genieOpenOn
            onToggled: on => wm.patchGeneral({ genieOpen: on })
        }

        StageSwitchRow {
            enabled: Features.genie && wm.genieOpenOn
            icon: "dashboard"
            title: "Tiled windows rise from the dock"
            subtitle: "New tiled windows opened any other way come out of their dock icon"
            checked: wm.general.genieTiled ?? true
            onToggled: on => wm.patchGeneral({ genieTiled: on })
        }

        StageSliderRow {
            enabled: Features.genie && wm.genieOpenOn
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
            enabled: Features.genie
            icon: "view_carousel"
            title: "Workspace switch"
            subtitle: "Animate changing workspace in the style below"
            checked: wm.genieWsOn
            onToggled: on => wm.patchGeneral({ genieWorkspace: on })
        }

        StageChoiceRow {
            enabled: Features.genie && wm.genieWsOn
            title: "Workspace style"
            options: [{ value: "dot", label: "Into the bar", icon: "trip_origin" }, { value: "glide", label: "Glide", icon: "swipe" }, { value: "carousel", label: "Carousel hop", icon: "view_carousel" }]
            current: wm.genieWsStyle
            onPicked: v => wm.patchGeneral({ genieWorkspaceStyle: v })
        }

        StageNote {
            visible: wm.genieWsStyle === "dot"
            content: "Windows go into the old workspace dot and come out of the new one in your style. This needs a workspaces item in the bar."
        }

        StageNote {
            visible: wm.genieWsStyle === "glide"
            content: "Each window slides on its own spring, the leading window first, then settles."
        }

        StageNote {
            visible: wm.genieWsStyle === "carousel"
            content: "The desktop zooms out to show workspaces side by side, glides to the next one and zooms back in."
        }

        StageSliderRow {
            enabled: Features.genie && wm.genieWsOn
            title: "Workspace switch time"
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
            enabled: Features.genie && wm.genieWsOn
            icon: "rotate_right"
            title: "Lean in flight"
            subtitle: "Windows tilt away and shrink a little while they travel"
            checked: wm.general.genieGlideLean ?? true
            onToggled: on => wm.patchGeneral({ genieGlideLean: on })
        }

        StageSliderRow {
            visible: wm.genieWsStyle === "carousel"
            enabled: Features.genie && wm.genieWsOn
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
            enabled: Features.genie && wm.genieWsOn
            icon: "label"
            title: "Workspace cards"
            subtitle: "Show a card and the workspace name behind each workspace while zoomed out"
            checked: wm.general.genieCarouselCards ?? true
            onToggled: on => wm.patchGeneral({ genieCarouselCards: on })
        }

        StageSwitchRow {
            enabled: Features.genie
            icon: "swap_horiz"
            title: "Window moves"
            subtitle: "Tiled windows that swap or move travel in your style"
            checked: wm.general.genieMove ?? true
            onToggled: on => wm.patchGeneral({ genieMove: on })
        }

        StageSliderRow {
            enabled: Features.genie && (wm.general.genieMove ?? true)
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
            enabled: Features.genie
            icon: "minimize"
            title: "Minimize into the dock"
            subtitle: "Minimized windows go into their dock icon and come back out when you click it"
            checked: wm.general.genieMinimize ?? true
            onToggled: on => wm.patchGeneral({ genieMinimize: on })
        }

        StageSwitchRow {
            enabled: Features.genie
            icon: "ads_click"
            title: "Click a focused app to minimize it"
            subtitle: "Clicking the dock icon of the window you're using hides it, like a taskbar"
            checked: wm.general.genieClickMinimize ?? true
            onToggled: on => wm.patchGeneral({ genieClickMinimize: on })
        }

        StageNote {
            content: "For a shortcut, bind a key to quickshell:minimize, for example hl.bind(\"SUPER + M\", hl.dsp.global(\"quickshell:minimize\"))."
        }

        StageHeading { text: "Overview and edit mode" }

        StageSwitchRow {
            enabled: Features.genie
            icon: "overview"
            title: "Fly windows into the overview"
            subtitle: "Your windows shrink into the overview's preview when it opens and fly back out when it closes"
            checked: wm.general.genieOverview ?? false
            onToggled: on => wm.patchGeneral({ genieOverview: on })
        }

        StageSwitchRow {
            enabled: Features.genie
            icon: "edit"
            title: "Step windows back in edit mode"
            subtitle: "Windows shrink toward the middle and dim while you edit the bar, dock and widgets"
            checked: wm.general.genieRecede ?? true
            onToggled: on => wm.patchGeneral({ genieRecede: on })
        }

        StageHeading { text: "Closing" }

        StageSwitchRow {
            enabled: Features.genie
            icon: "move_to_inbox"
            title: "Close into the dock"
            subtitle: "Closing an app's window sends it back into its dock icon"
            checked: wm.genieCloseOn
            onToggled: on => wm.patchGeneral({ genieClose: on })
        }

        StageSliderRow {
            enabled: Features.genie && wm.genieCloseOn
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
