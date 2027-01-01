import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    PwNodePeakMonitor { id: inputPeak; node: ServicePipewire.source }

    function fmtRate(node) {
        const p = node?.properties ?? ({})
        let r = parseInt(p["audio.rate"] ?? "")
        if (isNaN(r)) {
            const nr = String(p["node.rate"] ?? "")
            const slash = nr.indexOf("/")
            if (slash >= 0)
                r = parseInt(nr.slice(slash + 1))
        }
        if (isNaN(r) || r <= 0)
            return ""
        const k = r / 1000
        return (r % 1000 === 0 ? k : k.toFixed(1)) + " kHz"
    }

    function fmtChannels(node) {
        const n = node?.audio?.channels?.length ?? 0
        if (n <= 0)
            return ""
        return ({ 1: "Mono", 2: "Stereo", 6: "5.1", 8: "7.1" })[n] ?? n + " channels"
    }

    function fmtLatency(node) {
        const parts = String(node?.properties?.["node.latency"] ?? "").split("/")
        if (parts.length !== 2)
            return ""
        const q = parseInt(parts[0])
        const r = parseInt(parts[1])
        if (isNaN(q) || isNaN(r) || r <= 0)
            return ""
        return Math.round(q / r * 1000) + " ms"
    }

    function fmtBus(node) {
        const p = node?.properties ?? ({})
        const bus = String(p["device.bus"] ?? "")
        const api = String(p["device.api"] ?? "")
        return (bus !== "" ? bus : api).toUpperCase()
    }

    function details(node) {
        return [root.fmtRate(node), root.fmtChannels(node), root.fmtLatency(node), root.fmtBus(node)].filter(x => x !== "").join(" · ")
    }

    function appName(stream) {
        return stream?.properties?.["application.name"] || stream?.name || "Unknown"
    }

    readonly property bool fxOn: Features.soundFx && ServiceSoundFx.enabled
    readonly property string fxLine: Features.missingTool("soundFx") ? Features.needs("soundFx")
        : !root.fxOn ? "Bass, warmth and clarity for everything you play"
        : ServiceSoundFx.error !== "" ? ServiceSoundFx.error
        : ServiceSoundFx.styleLabel + (ServiceSoundFx.bass !== 0 ? " · bass " + (ServiceSoundFx.bass > 0 ? "+" : "") + ServiceSoundFx.bass + " dB" : "")

    StageView {
        StagePage {
            stageId: "front"

            StageCard {
                first: true
                icon: "volume_up"
                title: "Volume"
                subtitle: root.details(ServicePipewire.sink)

                controls: SoundLevel {
                    level: ServicePipewire.volume
                    onMoved: v => ServicePipewire.setVolume(v)
                }

                SoundDeviceRow {
                    title: "Output"
                    devices: ServicePipewire.sinks
                    selected: ServicePipewire.sink
                    onChosen: node => ServicePipewire.setAudioSink(node)
                }
            }

            StageCard {
                icon: "mic"
                title: "Microphone"
                subtitle: root.details(ServicePipewire.source)

                controls: SoundLevel {
                    level: ServicePipewire.micVolume
                    peak: inputPeak.peak
                    showPeak: true
                    onMoved: v => ServicePipewire.setMicVolume(v)
                }

                SoundDeviceRow {
                    title: "Input"
                    devices: ServicePipewire.sources
                    selected: ServicePipewire.source
                    onChosen: node => ServicePipewire.setAudioSource(node)
                }
            }

            StageCard {
                icon: "music_note"
                title: "Playing now"
                subtitle: ServicePipewire.playbacks.length === 0 ? "Apps show up here with their own volume while they play sound"
                    : ServicePipewire.playbacks.length === 1 ? "1 app" : ServicePipewire.playbacks.length + " apps, each with its own volume"

                Repeater {
                    model: ServicePipewire.playbacks

                    StageLevelRow {
                        required property var modelData
                        icon: "graphic_eq"
                        title: root.appName(modelData)
                        subtitle: modelData.properties?.["media.name"] ?? ""
                        from: 0
                        to: 1
                        current: modelData.audio?.volume ?? 0
                        format: v => Math.round(v * 100) + "%"
                        onMoved: v => ServicePipewire.setSinkVolume(modelData, v)
                    }
                }
            }

            StageCard {
                icon: "equalizer"
                title: "Sound effects"
                subtitle: root.fxLine
                switchable: true
                checked: root.fxOn
                more: 3
                target: "soundEffects"
                onToggled: on => ServiceSoundFx.set({ soundFxOn: on })

                StageChoiceRow {
                    title: "Style"
                    subtitle: "Bass boost adds weight, Warm softens, Clear vocals lifts voices"
                    options: Features.soundFx ? ServiceSoundFx.styles : []
                    current: Features.soundFx ? ServiceSoundFx.style : ""
                    onPicked: v => ServiceSoundFx.set({ soundFxStyle: v })
                }
            }

            StageCard {
                icon: "forest"
                title: "Soundscape"
                switchable: true
                checked: Features.soundscape
                onToggled: on => Features.set("soundscape", on)
                subtitle: Features.missingTool("soundscape") ? Features.needs("soundscape")
                    : !Features.soundscape || ServiceSoundscape.active.length === 0 ? "Rain, a fireplace, a café and more while you work"
                    : (ServiceSoundscape.playing ? "Playing " : "Ready to play ") + ServiceSoundscape.summary
                more: 9
                target: Features.soundscape ? "soundscape" : ""

                controls: M3IconButton {
                    visible: Features.soundscape
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    icon: Features.soundscape && ServiceSoundscape.playing ? "pause" : "play_arrow"
                    iconSize: 20
                    tip: Features.soundscape && ServiceSoundscape.playing ? "Pause" : "Play"
                    onClicked: ServiceSoundscape.toggle()
                }

                StageLevelRow {
                    title: "Volume"
                    subtitle: "For the whole mix"
                    from: 0
                    to: 100
                    step: 1
                    current: Features.soundscape ? ServiceSoundscape.master : 0
                    format: v => Math.round(v) + "%"
                    onMoved: v => ServiceSoundscape.setMaster(v)
                }

                StageSwitchRow {
                    title: "Quieter while music plays"
                    subtitle: "Drops to a third when a song starts"
                    checked: Features.soundscape && ServiceSoundscape.duckWithMusic
                    onToggled: on => ServiceSoundscape.setDuck(on)
                }
            }

            StageGap { slim: true }

            StageRow {
                icon: "touch_app"
                title: "Step ticks"
                subtitle: ServiceTicks.enabled ? ServiceTicks.soundLabel + " on " + ({ both: "volume and brightness", volume: "volume", brightness: "brightness" })[ServiceTicks.scope]
                    : "A short click each time volume or brightness moves a step"
                target: "ticks"

                CustomToogle {
                    isToggleOn: ServiceTicks.enabled
                    onToggled: state => ServiceTicks.set({ tickOn: state })
                }
            }
        }

        StageLazy {
            stageId: "soundEffects"

            StagePage {
                stageId: "soundEffects"
                title: "Sound effects"

                StageCard {
                    first: true
                    icon: "equalizer"
                    title: "Sound effects"
                    subtitle: root.fxLine
                    switchable: true
                    checked: root.fxOn
                    onToggled: on => ServiceSoundFx.set({ soundFxOn: on })
                }

                StageGap { slim: true }

                StageLevelRow {
                    locked: !ServiceSoundFx.enabled
                    title: "Bass"
                    subtitle: "Added on top of the style"
                    from: -6
                    to: 12
                    step: 1
                    current: ServiceSoundFx.bass
                    format: v => (v > 0 ? "+" : "") + Math.round(v) + " dB"
                    onCommitted: v => ServiceSoundFx.set({ soundFxBass: Math.round(v) })
                }

                StageLevelRow {
                    locked: !ServiceSoundFx.enabled
                    title: "Treble"
                    subtitle: "Added on top of the style"
                    from: -6
                    to: 9
                    step: 1
                    current: ServiceSoundFx.treble
                    format: v => (v > 0 ? "+" : "") + Math.round(v) + " dB"
                    onCommitted: v => ServiceSoundFx.set({ soundFxTreble: Math.round(v) })
                }

                StageChoiceRow {
                    locked: !ServiceSoundFx.enabled
                    title: "Listening on"
                    subtitle: ServiceSoundFx.target === "auto" && ServiceSoundFx.detected !== ""
                        ? "Detected: " + ServiceSoundFx.detected + ". Speakers get harmonic bass instead of a deep boost they can't play."
                        : "Speakers get harmonic bass instead of a deep boost they can't play"
                    options: [
                        { value: "auto", label: "Auto", icon: "auto_mode" },
                        { value: "speakers", label: "Speakers", icon: "laptop" },
                        { value: "headphones", label: "Headphones", icon: "headphones" }
                    ]
                    current: ServiceSoundFx.target
                    onPicked: v => ServiceSoundFx.set({ soundFxTarget: v })
                }

                StageNote {
                    icon: "equalizer"
                    content: "Runs through EasyEffects in the background. A limiter at the end keeps boosts from distorting."
                }
            }
        }

        StageLazy {
            stageId: "soundscape"

            StagePage {
                stageId: "soundscape"
                title: "Soundscape"

                Repeater {
                    model: ServiceSoundscape.channels

                    StageLevelRow {
                        id: channelRow
                        required property var modelData
                        icon: channelRow.modelData.icon
                        title: channelRow.modelData.name
                        from: 0
                        to: 100
                        step: 1
                        current: ServiceSoundscape.level(channelRow.modelData.key)
                        format: v => v < 1 ? "Off" : Math.round(v) + "%"
                        onMoved: v => ServiceSoundscape.setLevel(channelRow.modelData.key, v)
                    }
                }
            }
        }

        StageLazy {
            stageId: "ticks"

            StagePage {
                stageId: "ticks"
                title: "Step ticks"

                StageCard {
                    first: true
                    icon: "touch_app"
                    title: "Step ticks"
                    subtitle: "A short click each time volume or brightness moves a step"
                    switchable: true
                    checked: ServiceTicks.enabled
                    onToggled: on => ServiceTicks.set({ tickOn: on })
                }

                StageGap { slim: true }

                StageChoiceRow {
                    locked: !ServiceTicks.enabled
                    title: "Sound"
                    subtitle: "Picking one plays it once"
                    options: ServiceTicks.sounds
                    current: ServiceTicks.sound
                    onPicked: v => {
                        ServiceTicks.set({ tickSound: v })
                        ServiceTicks.preview()
                    }
                }

                StageChoiceRow {
                    locked: !ServiceTicks.enabled
                    title: "Tick on"
                    subtitle: "Which changes make a sound"
                    options: [
                        { value: "both", label: "Both", icon: "tune" },
                        { value: "volume", label: "Volume", icon: "volume_up" },
                        { value: "brightness", label: "Brightness", icon: "light_mode" }
                    ]
                    current: ServiceTicks.scope
                    onPicked: v => ServiceTicks.set({ tickFor: v })
                }

                StageChoiceRow {
                    locked: !ServiceTicks.enabled
                    title: "Pitch"
                    subtitle: "Rising pitch lets you hear the level without looking"
                    options: [
                        { value: "rise", label: "Rises with level", icon: "trending_up" },
                        { value: "fixed", label: "Fixed", icon: "horizontal_rule" }
                    ]
                    current: ServiceTicks.rising ? "rise" : "fixed"
                    onPicked: v => ServiceTicks.set({ tickPitch: v })
                }

                StageLevelRow {
                    locked: !ServiceTicks.enabled
                    title: "Tick loudness"
                    subtitle: "Relative to your volume, which still applies on top"
                    from: 0
                    to: 100
                    step: 5
                    current: ServiceTicks.loudness
                    format: v => Math.round(v) + "%"
                    onCommitted: v => {
                        ServiceTicks.set({ tickLoudness: Math.round(v) })
                        ServiceTicks.preview()
                    }
                }

                StageNote {
                    icon: "library_music"
                    title: "Where the sounds come from"
                    content: "Clicks from Kenney's CC0 interface packs and the KDE Ocean sound theme. Volume ticks play at the new volume, so they get louder as you turn it up."
                }
            }
        }
    }
}
