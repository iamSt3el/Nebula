import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Widgets as WM
import qs.modules.services

Item {
    id: root
    anchors.fill: parent

    readonly property var widgets: SettingsConfig.widgets ?? ({})
    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool panelOn: root.widgets.showWidgets ?? true
    readonly property bool visOn: root.general.musicVisOn ?? false
    readonly property string visStyle: (root.general.musicVisStyle ?? "Wave") === "Mirror" ? "Wave" : (root.general.musicVisStyle ?? "Wave")
    readonly property string visEdge: root.general.musicVisEdge ?? "bottom"
    readonly property string visLine: (root.visStyle === "Neon" ? "Neon line" : root.visStyle === "LED" ? "LED blocks" : root.visStyle)
        + (root.visEdge === "all" ? " on all sides" : " along the " + root.visEdge) + " · " + (root.general.musicVisColor ?? "Primary") + " · " + (root.general.musicVisFps ?? "30 fps")
    readonly property var opacitySteps: [
        { value: 0.30, label: "Clear" }, { value: 0.45, label: "Frosted" }, { value: 0.60, label: "Hazy" },
        { value: 0.75, label: "Light" }, { value: 0.90, label: "Solid" }
    ]
    readonly property real cardOpacity: {
        const cur = root.widgets.cardOpacity ?? 0.60
        let best = root.opacitySteps[0].value
        for (const s of root.opacitySteps)
            if (Math.abs(s.value - cur) < Math.abs(best - cur))
                best = s.value
        return best
    }
    readonly property int placedCount: {
        let n = 0
        const cat = WM.WidgetCatalog.catalog
        for (let i = 0; i < cat.length; i++)
            for (let j = 0; j < cat[i].items.length; j++)
                if (WM.WidgetCatalog.isActive(cat[i].items[j]))
                    n++
        return n
    }

    function patchWidgets(p) {
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, p)
    }

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    function openStudio(add) {
        GlobalStates.settingsOpen = false
        GlobalStates.widgetOpenAdd = add
        GlobalStates.openEdit("desktop")
    }

    readonly property string side: root.general.notesSide ?? "L"
    readonly property bool stacked: (root.general.notesLayout ?? "stack") === "stack"
    readonly property string anchorAt: root.general.notesAnchor ?? "top"
    readonly property var widths: [300, 340, 400]
    readonly property var noteWidths: [{ value: 300, label: "Compact" }, { value: 340, label: "Regular" }, { value: 400, label: "Wide" }]
    readonly property int cardWidth: root.widths[root.nearest(root.widths, root.general.notesCardWidth ?? 340)]
    readonly property int offset: root.general.notesOffset ?? 200
    readonly property int gap: root.general.notesGap ?? 12
    readonly property var notes: (Features.notes ? ServiceNotes.notes : []).slice().sort((a, b) => a.y - b.y)

    function set(key, value) {
        const o = {}
        o[key] = value
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, o)
    }

    function nearest(list, v) {
        let best = 0
        for (let i = 1; i < list.length; i++)
            if (Math.abs(list[i] - v) < Math.abs(list[best] - v))
                best = i
        return best
    }

    function openNote(id) {
        GlobalStates.settingsOpen = false
        ServiceNotes.openId = id
    }

    StageView {
        StagePage {
            stageId: "front"

            StageCard {
                first: true
                icon: "widgets"
                title: "Desktop widgets"
                subtitle: root.panelOn ? root.placedCount + (root.placedCount === 1 ? " widget on the desktop" : " widgets on the desktop") : "Widgets hidden"
                switchable: true
                checked: root.panelOn
                onToggled: on => root.patchWidgets({ showWidgets: on })

                StageDropdownRow {
                    title: "Widget cards"
                    subtitle: "Frost lets the wallpaper through"
                    options: ["Solid", "Frost"]
                    current: WidgetSizes.cardStyle === "flat" ? "Solid" : "Frost"
                    dropdownWidth: 160
                    onPicked: name => root.patchWidgets({ cardStyle: name === "Solid" ? "flat" : "frosted" })
                }

                StageDropdownRow {
                    visible: WidgetSizes.cardStyle !== "flat"
                    title: "How clear"
                    subtitle: "How much wallpaper shows through widget cards"
                    options: root.opacitySteps.map(o => o.label)
                    current: root.opacitySteps.find(o => o.value === root.cardOpacity)?.label ?? ""
                    dropdownWidth: 160
                    onPicked: name => root.patchWidgets({ cardOpacity: root.opacitySteps.find(o => o.label === name).value })
                }

                StageDropdownRow {
                    title: "Network speed updates"
                    subtitle: "How often widgets re-read upload and download"
                    options: ["1 s", "2 s", "5 s", "10 s", "30 s"]
                    current: root.widgets.networkGraphInterval ?? "2 s"
                    dropdownWidth: 160
                    onPicked: name => root.patchWidgets({ networkGraphInterval: name })
                }

                RowLayout {
                    Layout.topMargin: 6
                    spacing: 8

                    M3Button {
                        icon: "open_with"
                        label: "Arrange"
                        onClicked: root.openStudio(false)
                    }

                    M3Button {
                        variant: "tonal"
                        icon: "add_circle"
                        label: "Widget"
                        onClicked: root.openStudio(true)
                    }
                }
            }

            StageCard {
                icon: "graphic_eq"
                title: "Music visualiser"
                subtitle: root.visOn ? root.visLine : "Moves with whatever is playing"
                switchable: true
                checked: root.visOn
                more: root.visStyle === "String" ? 10 : 9
                target: "visualizer"
                onToggled: on => Features.set("visualiser", on)

                StageChoiceRow {
                    title: "Style"
                    options: [
                        { value: "Wave", label: "Wave" },
                        { value: "Neon", label: "Neon line" },
                        { value: "LED", label: "LED blocks" },
                        { value: "Chart", label: "Chart" },
                        { value: "String", label: "String" }
                    ]
                    current: root.visStyle
                    onPicked: v => root.patchGeneral({ musicVisStyle: v })
                }

                StageChoiceRow {
                    title: "Edge"
                    subtitle: root.visEdge === "all" ? "One wave round the whole screen, bass at the bottom, treble at the top" : ""
                    options: [
                        { value: "bottom", label: "Bottom" },
                        { value: "top", label: "Top" },
                        { value: "left", label: "Left" },
                        { value: "right", label: "Right" },
                        { value: "all", label: "All sides" }
                    ]
                    current: root.visEdge
                    onPicked: v => root.patchGeneral({ musicVisEdge: v })
                }

                StageLevelRow {
                    title: "Height"
                    subtitle: "How far it reaches in from the edge"
                    from: 60
                    to: 500
                    step: 10
                    current: root.general.musicVisHeight ?? 200
                    format: v => Math.round(v) + " px"
                    onCommitted: v => root.patchGeneral({ musicVisHeight: Math.round(v) })
                }
            }

            StageCard {
                icon: "sticky_note_2"
                title: "Desk notes"
                switchable: true
                checked: Features.notes
                onToggled: on => Features.set("notes", on)
                subtitle: !Features.notes ? "Notes that tuck into the screen edge" : root.notes.length + (root.notes.length === 1 ? " note" : " notes") + " · " + root.cardWidth + " px wide · "
                    + (root.stacked ? "stacked from the " + root.anchorAt : "placed freely")
                more: 1 + (root.stacked ? (root.anchorAt === "middle" ? 2 : 3) : 0)
                target: Features.notes ? "notesPlacement" : ""

                controls: M3Button {
                    visible: Features.notes
                    variant: "tonal"
                    icon: "add"
                    label: "Note"
                    onClicked: root.openNote(ServiceNotes.add())
                }

                StageDropdownRow {
                    title: "Screen edge"
                    options: ["Left", "Right"]
                    current: root.side === "R" ? "Right" : "Left"
                    dropdownWidth: 160
                    onPicked: name => {
                        const v = name === "Right" ? "R" : "L"
                        root.set("notesSide", v)
                        ServiceNotes.moveAll(v)
                    }
                }

                StageDropdownRow {
                    title: "Arrangement"
                    options: ["Stacked", "Free"]
                    current: root.stacked ? "Stacked" : "Free"
                    dropdownWidth: 160
                    onPicked: name => root.set("notesLayout", name === "Stacked" ? "stack" : "free")
                }
            }
        }

        StageLazy {
            stageId: "visualizer"

            StagePage {
                stageId: "visualizer"
                title: "Music visualiser"

                StageCard {
                    first: true
                    icon: "graphic_eq"
                    title: "Music visualiser"
                    subtitle: "Moves with whatever is playing"
                    switchable: true
                    checked: root.visOn
                    onToggled: on => Features.set("visualiser", on)
                }

                StageHeading { text: "Look" }

                StageDropdownRow {
                    locked: !root.visOn
                    title: "Colour"
                    subtitle: "Theme role for the bars and their ghost cap"
                    options: ["Primary", "Secondary", "Tertiary", "Two-tone", "Deep", "Warm"]
                    current: root.general.musicVisColor ?? "Primary"
                    onPicked: name => root.patchGeneral({ musicVisColor: name })
                }

                StageLevelRow {
                    locked: !root.visOn
                    title: "Brightness"
                    subtitle: "How strongly it shows over the wallpaper"
                    from: 15
                    to: 100
                    step: 5
                    current: root.general.musicVisBrightness ?? 75
                    format: v => Math.round(v) + "%"
                    onCommitted: v => root.patchGeneral({ musicVisBrightness: Math.round(v) })
                }

                StageLevelRow {
                    locked: !root.visOn
                    title: "Bars"
                    subtitle: "Number of frequency bands to render"
                    from: 10
                    to: 256
                    step: 2
                    current: root.general.musicVisBars ?? 60
                    onCommitted: v => root.patchGeneral({ musicVisBars: Math.round(v) })
                }

                StageLevelRow {
                    visible: root.visStyle === "String"
                    locked: !root.visOn
                    title: "String spacing"
                    subtitle: "Distance between the zig-zag strokes"
                    from: 4
                    to: 60
                    step: 1
                    current: root.general.musicVisStringGap ?? 12
                    format: v => Math.round(v) + " px"
                    onCommitted: v => root.patchGeneral({ musicVisStringGap: Math.round(v) })
                }

                StageSwitchRow {
                    locked: !root.visOn || root.visEdge === "all"
                    title: "Mirror"
                    subtitle: root.visEdge === "all"
                        ? "All sides is already mirrored: bass at the bottom, treble at the top"
                        : "Bass in the centre, treble out to both ends"
                    checked: root.general.musicVisMirror === true || root.general.musicVisStyle === "Mirror"
                    onToggled: on => root.patchGeneral(root.general.musicVisStyle === "Mirror"
                        ? { musicVisMirror: on, musicVisStyle: "Wave" } : { musicVisMirror: on })
                }

                StageSwitchRow {
                    locked: !root.visOn
                    title: "Colour by frequency"
                    subtitle: "Bass in your colour, fading to a second accent towards the treble"
                    checked: root.general.musicVisFreqColors ?? true
                    onToggled: on => root.patchGeneral({ musicVisFreqColors: on })
                }

                StageHeading { text: "Behaviour" }

                StageChoiceRow {
                    locked: !root.visOn
                    title: "Layer"
                    subtitle: "Draw it behind your desktop widgets or in front of them"
                    options: [
                        { value: "behind", label: "Behind widgets", icon: "flip_to_back" },
                        { value: "front", label: "In front", icon: "flip_to_front" }
                    ]
                    current: root.general.musicVisLayer ?? "behind"
                    onPicked: v => root.patchGeneral({ musicVisLayer: v })
                }

                StageSwitchRow {
                    locked: !root.visOn
                    title: "Beat pulse"
                    subtitle: "Flashes brighter and jumps a little on each bass hit"
                    checked: root.general.musicVisBeat ?? true
                    onToggled: on => root.patchGeneral({ musicVisBeat: on })
                }

                StageSwitchRow {
                    locked: !root.visOn
                    title: "Fade when quiet"
                    subtitle: "Sinks away after two seconds of silence and rises when sound comes back"
                    checked: root.general.musicVisFade ?? true
                    onToggled: on => root.patchGeneral({ musicVisFade: on })
                }

                StageDropdownRow {
                    locked: !root.visOn
                    title: "Frame rate"
                    subtitle: "Higher is smoother and costs more CPU"
                    options: ["15 fps", "30 fps", "60 fps", "90 fps", "120 fps"]
                    current: root.general.musicVisFps ?? "30 fps"
                    onPicked: name => root.patchGeneral({ musicVisFps: name })
                }
            }
        }

        StageLazy {
            stageId: "notesPlacement"

            StagePage {
                stageId: "notesPlacement"
                title: "Desk notes"

                StageDropdownRow {
                    title: "Note width"
                    subtitle: root.cardWidth + " px"
                    options: root.noteWidths.map(o => o.label)
                    current: root.noteWidths.find(o => o.value === root.cardWidth)?.label ?? ""
                    dropdownWidth: 160
                    onPicked: name => root.set("notesCardWidth", root.noteWidths.find(o => o.label === name).value)
                }

                StageDropdownRow {
                    visible: root.stacked
                    title: "Position"
                    options: ["Top", "Middle", "Bottom"]
                    current: root.anchorAt.charAt(0).toUpperCase() + root.anchorAt.slice(1)
                    dropdownWidth: 160
                    onPicked: name => root.set("notesAnchor", name.toLowerCase())
                }

                StageSpinRow {
                    visible: root.stacked && root.anchorAt !== "middle"
                    title: "Distance from the " + root.anchorAt
                    subtitle: "From the screen " + root.anchorAt
                    from: 0
                    to: 800
                    step: 20
                    suffix: " px"
                    current: root.offset
                    onStepped: v => root.set("notesOffset", v)
                }

                StageSpinRow {
                    visible: root.stacked
                    title: "Gap between notes"
                    subtitle: "Space between stacked notes"
                    from: 0
                    to: 48
                    step: 2
                    suffix: " px"
                    current: root.gap
                    onStepped: v => root.set("notesGap", v)
                }
            }
        }
    }
}
