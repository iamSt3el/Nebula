import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    readonly property int onCount: Features.list.filter(f => Features.on(f.id)).length
    readonly property var general: SettingsConfig.general ?? ({})
    readonly property var genieInfo: Features.byId.genie
    readonly property bool genieOpenOn: root.general.genieOpen ?? true
    readonly property bool genieCloseOn: root.general.genieClose ?? true
    readonly property int genieOpenMs: root.general.genieOpenMs ?? 520
    readonly property int genieCloseMs: root.general.genieCloseMs ?? 360

    readonly property string genieSummary: {
        if (!Features.genie)
            return root.genieInfo.description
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
            return "Needs " + f.pkg + " — install it to use this"
        return f.description
    }

    readonly property var game: SettingsConfig.gameMode ?? ({})
    readonly property var links: ({
        weather: { page: 6, stage: "" },
        events: { page: 6, stage: "" },
        visualiser: { page: 3, stage: "visualizer" },
        soundFx: { page: 1, stage: "soundEffects" },
        notes: { page: 3, stage: "notesPlacement" },
        hyprDisplays: { page: 15, stage: "" },
        hyprWindows: { page: 16, stage: "" },
        hyprInput: { page: 17, stage: "" },
        hyprBinds: { page: 17, stage: "shortcuts" }
    })

    function patchGame(p) {
        SettingsConfig.gameMode = Object.assign({}, SettingsConfig.gameMode, p)
    }

    function canOpen(id) {
        return root.links[id] !== undefined && Features.on(id)
    }

    function openLink(id) {
        const l = root.links[id]
        if (!l)
            return
        GlobalStates.settingsStage = l.stage
        GlobalStates.settingsPage = l.page
    }

    function openWindowMotion(from) {
        if (Features.hyprWindows) {
            GlobalStates.settingsStage = "windowMotion"
            GlobalStates.settingsPage = 16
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

            StageNote {
                content: root.onCount + " of " + Features.list.length + " features on. A feature that is off never starts: "
                    + "no background work, and its bar items, widgets and panels are hidden but keep their place. "
                    + "Turning one off reloads the shell once you close settings. Tap a feature that is on to open its settings."
            }

            Repeater {
                model: Features.groups

                ColumnLayout {
                    id: group
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 3

                    StageHeading { text: group.modelData }

                    Repeater {
                        model: Features.list.filter(f => f.group === group.modelData && f.id !== "genie")

                        StageRow {
                            id: featRow
                            required property var modelData
                            icon: featRow.modelData.icon
                            title: featRow.modelData.name
                            subtitle: root.subtitleOf(featRow.modelData)
                            tonal: Features.on(featRow.modelData.id)
                            clickable: true
                            onClicked: {
                                if (root.canOpen(featRow.modelData.id))
                                    root.openLink(featRow.modelData.id)
                                else
                                    Features.set(featRow.modelData.id, !Features.on(featRow.modelData.id))
                            }

                            CustomToogle {
                                isToggleOn: Features.on(featRow.modelData.id)
                                onToggled: state => Features.set(featRow.modelData.id, state)
                            }
                        }
                    }

                    StageRow {
                        id: genieRow
                        visible: group.modelData === root.genieInfo.group
                        icon: root.genieInfo.icon
                        title: root.genieInfo.name
                        subtitle: root.genieSummary
                        tonal: Features.genie
                        clickable: true
                        onClicked: root.openWindowMotion(genieRow)

                        CustomToogle {
                            isToggleOn: Features.genie
                            onToggled: state => Features.set("genie", state)
                        }
                    }
                }
            }
        }

        StageLazy {
            stageId: "gameMode"

            StagePage {
                stageId: "gameMode"
                title: "Game mode"

                StageHero {
                    tone: ServiceGameMode.active ? "primary" : "plain"
                    icon: "sports_esports"
                    title: ServiceGameMode.active ? "Game mode is on" : "Game mode is off"
                    subtitle: "Turn it off again with your settings shortcut"

                    M3Button {
                        icon: ServiceGameMode.active ? "stop" : "play_arrow"
                        label: ServiceGameMode.active ? "Turn off" : "Turn on"
                        onClicked: ServiceGameMode.active = !ServiceGameMode.active
                    }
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
            stageId: Features.hyprWindows ? "" : "windowMotion"
        }
    }
}
