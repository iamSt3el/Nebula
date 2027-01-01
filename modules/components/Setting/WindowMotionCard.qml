import QtQuick
import qs.modules.settings
import qs.modules.services

StageCard {
    id: card

    property bool compact: false

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool workspaceOn: card.general.genieWorkspace ?? true
    readonly property bool moveOn: card.general.genieMove ?? true
    readonly property bool built: Plugins.ready("motion")

    function patch(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    icon: "auto_awesome"
    title: "Window motion"
    subtitle: card.built ? "Windows open out of what you clicked and close back into the dock"
        : card.target !== "" ? "Needs to be built first. Open it to build"
        : "Build it below, then turn it on"
    switchable: true
    switchEnabled: card.built
    checked: Features.genie
    onToggled: on => Features.set("genie", on)

    StageChoiceRow {
        visible: !card.compact
        title: "Style"
        subtitle: ServiceGenie.style === "shape" ? "A scalloped shape travels out and squares into the window"
            : ServiceGenie.style === "handoff" ? "What you clicked grows into the window"
            : ServiceGenie.style === "beam" ? "A cone of light prints the window in"
            : "The window pours out of the icon and back into it"
        options: [{ value: "genie", label: "Genie" }, { value: "shape", label: "Shape morph" }, { value: "handoff", label: "Handoff" }, { value: "beam", label: "Beam" }]
        current: ServiceGenie.style
        onPicked: v => card.patch({ genieStyle: v })
    }

    StageChoiceRow {
        visible: !card.compact
        locked: !card.workspaceOn
        title: "Workspace style"
        subtitle: !card.workspaceOn ? "Workspace switch is off"
            : ServiceGenie.workspaceStyle === "glide" ? "Each window slides on its own spring, then settles"
            : ServiceGenie.workspaceStyle === "carousel" ? "The desktop zooms out, passes the workspaces in between and zooms back in"
            : ServiceGenie.workspaceStyle === "reshape" ? "The windows on screen turn into the next workspace's windows"
            : ServiceGenie.workspaceStyle === "curtain" ? "Windows part to the sides and the next workspace steps forward"
            : "Windows go into the workspace dot in the bar"
        options: [{ value: "dot", label: "Into the bar" }, { value: "glide", label: "Glide" }, { value: "carousel", label: "Carousel hop" }, { value: "reshape", label: "Reshape" }, { value: "curtain", label: "Curtain" }]
        current: ServiceGenie.workspaceStyle
        onPicked: v => card.patch({ genieWorkspaceStyle: v })
    }

    StageChoiceRow {
        visible: !card.compact
        locked: !card.moveOn
        title: "Move style"
        subtitle: !card.moveOn ? "Window moves are off"
            : ServiceGenie.moveStyle === "shape" ? "A window flies to its new tile as a scalloped shape"
            : ServiceGenie.moveStyle === "elastic" ? "The front edge rushes ahead and the back edge catches up"
            : ServiceGenie.moveStyle === "around" ? "Swapping windows step around each other"
            : "A window bends as it goes and its tail catches up"
        options: [{ value: "slinky", label: "Slinky" }, { value: "shape", label: "Shape flight" }, { value: "elastic", label: "Elastic" }, { value: "around", label: "Around" }]
        current: ServiceGenie.moveStyle
        onPicked: v => card.patch({ genieMoveStyle: v })
    }

    StageChoiceRow {
        visible: !card.compact
        title: "Dragging"
        subtitle: ServiceGenie.dragStyle === "sway" ? "A dragged window swings from the point you hold"
            : ServiceGenie.dragStyle === "jelly" ? "A dragged window wobbles like jelly"
            : "A dragged window stays stiff"
        options: [{ value: "none", label: "Off" }, { value: "sway", label: "Sway" }, { value: "jelly", label: "Jelly" }]
        current: ServiceGenie.dragStyle
        onPicked: v => card.patch({ genieDragStyle: v })
    }
}
