import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    readonly property var groupIcons: ({
        "Connect": "devices_other",
        "Information": "partly_cloudy_day",
        "Reading and sound": "auto_stories",
        "Hyprland": "grid_view",
        "Desktop": "desktop_windows"
    })
    readonly property var general: SettingsConfig.general ?? ({})
    readonly property var genieInfo: Features.byId.genie
    readonly property bool genieOpenOn: root.general.genieOpen ?? true
    readonly property bool genieCloseOn: root.general.genieClose ?? true
    readonly property int genieOpenMs: root.general.genieOpenMs ?? 520
    readonly property int genieCloseMs: root.general.genieCloseMs ?? 360

    readonly property string genieSummary: {
        if (!Features.genie)
            return root.genieInfo.brief
        const parts = []
        if (root.genieOpenOn)
            parts.push("Opens in " + root.genieOpenMs + " ms")
        if (root.genieCloseOn)
            parts.push("closes in " + root.genieCloseMs + " ms")
        if (parts.length === 0)
            return "Opening and closing are both off"
        const s = parts.join(" · ")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    function subtitleOf(f) {
        if (Features.missingTool(f.id))
            return Features.needs(f.id)
        if (!Features.built(f.id))
            return "Needs to be built first. Open it to build"
        return f.id === "genie" ? root.genieSummary : f.brief ?? f.description
    }

    readonly property var game: SettingsConfig.gameMode ?? ({})
    readonly property var links: ({
        clipboard: { page: 6, stage: "", label: "Clipboard" },
        wiz: { page: 6, stage: "smartLight", label: "Smart light", gated: true },
        reading: { page: 6, stage: "readingFilter" },
        soundscape: { page: 1, stage: "", label: "Soundscape" },
        weather: { page: 6, stage: "", label: "Weather" },
        events: { page: 6, stage: "", label: "Online calendars" },
        visualiser: { page: 3, stage: "visualizer" },
        soundFx: { page: 1, stage: "soundEffects" },
        notes: { page: 3, stage: "notesPlacement", label: "Desk notes", gated: true },
        hyprDisplays: { page: 15, stage: "" },
        hyprWindows: { page: 16, stage: "" },
        hyprInput: { page: 17, stage: "" },
        hyprBinds: { page: 17, stage: "shortcuts" }
    })

    function patchGame(p) {
        SettingsConfig.gameMode = Object.assign({}, SettingsConfig.gameMode, p)
    }

    function canOpen(id) {
        return root.links[id] !== undefined && (Features.on(id) || !Features.byId[id].hypr)
    }

    function openLink(id) {
        const l = root.links[id]
        if (!l)
            return
        const deep = l.stage !== "" && (Features.on(id) || !l.gated)
        GlobalStates.showSettings(l.page, deep ? l.stage : "", deep ? "" : l.label ?? "", deep ? 20 : -1)
    }

    function openWindowMotion(from) {
        if (Features.hyprWindows) {
            GlobalStates.showSettings(16, "windowMotion", "", 20)
        } else {
            view.push("windowMotion", from)
        }
    }

    StageView {
        id: view

        StagePage {
            stageId: "front"

            StageRow {
                icon: "sports_esports"
                title: "Game mode"
                subtitle: "Hides the bar, widgets and dock, holds back popups and turns off effects"
                tonal: ServiceGameMode.active
                target: "gameMode"

                CustomToogle {
                    isToggleOn: ServiceGameMode.active
                    onToggled: state => ServiceGameMode.active = state
                }
            }

            Repeater {
                model: Features.groups

                StageCard {
                    id: group
                    required property string modelData
                    readonly property var members: Features.list.filter(f => f.group === group.modelData)
                    icon: root.groupIcons[group.modelData] ?? "category"
                    title: group.modelData
                    subtitle: group.members.filter(f => Features.on(f.id)).length + " of " + group.members.length + " on"

                    Repeater {
                        model: group.members

                        StageRow {
                            id: featRow
                            required property var modelData
                            readonly property string fid: featRow.modelData.id
                            readonly property bool on: Features.on(featRow.fid)
                            icon: featRow.modelData.icon
                            quiet: !featRow.on
                            title: featRow.modelData.name
                            subtitle: root.subtitleOf(featRow.modelData)
                            clickable: true
                            chevron: featRow.fid === "genie" || root.canOpen(featRow.fid)
                            onClicked: {
                                if (featRow.fid === "genie")
                                    root.openWindowMotion(featRow)
                                else if (root.canOpen(featRow.fid))
                                    root.openLink(featRow.fid)
                                else
                                    Features.set(featRow.fid, !featRow.on)
                            }

                            CustomToogle {
                                isToggleOn: featRow.on
                                enabled: Features.built(featRow.fid)
                                opacity: enabled ? 1 : 0.38
                                onToggled: state => Features.set(featRow.fid, state)
                            }
                        }
                    }
                }
            }

            StageNote {
                title: "What off does"
                content: "An off feature never starts, and its bar items, widgets and panels hide but keep their place. "
                    + "Turning most of them off reloads the shell after you close settings. An arrow opens a feature's own settings."
            }
        }

        StageLazy {
            stageId: "gameMode"

            StagePage {
                stageId: "gameMode"
                title: "Game mode"

                StageCard {
                    first: true
                    icon: "sports_esports"
                    title: "Game mode"
                    subtitle: "Turn it off again with your settings shortcut"
                    switchable: true
                    checked: ServiceGameMode.active
                    onToggled: on => ServiceGameMode.active = on
                }

                StageHeading { text: "While it is on" }

                StageSwitchRow {
                    title: "Hide the bar"
                    subtitle: "Window gaps drop to zero too"
                    checked: root.game.hideBar ?? true
                    onToggled: on => root.patchGame({ hideBar: on })
                }

                StageSwitchRow {
                    title: "Hide widgets and dock"
                    subtitle: "Desktop widgets, the dock and the music visualiser"
                    checked: root.game.hideWidgets ?? true
                    onToggled: on => root.patchGame({ hideWidgets: on })
                }

                StageSwitchRow {
                    title: "Do not disturb"
                    subtitle: "Popups wait; they still reach the notification center"
                    checked: root.game.dnd ?? true
                    onToggled: on => root.patchGame({ dnd: on })
                }

                StageSwitchRow {
                    title: "Performance tweaks"
                    subtitle: "No blur, shadows or animations; your Hyprland config reloads on exit"
                    checked: root.game.hyprPerf ?? true
                    onToggled: on => root.patchGame({ hyprPerf: on })
                }
            }
        }

        WindowMotionStage {
            full: true
            stageId: Features.hyprWindows ? "" : "windowMotion"
        }
    }
}
