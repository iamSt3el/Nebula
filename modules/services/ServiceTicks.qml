pragma Singleton

import QtQuick
import Quickshell
import qs.modules.settings

Singleton {
    id: root

    readonly property var sounds: [
        { value: "click-2", label: "Click 2", icon: "touch_app" },
        { value: "click-3", label: "Click 3", icon: "touch_app" },
        { value: "click-4", label: "Click 4", icon: "touch_app" },
        { value: "click-5", label: "Click 5", icon: "touch_app" },
        { value: "ui-click-4", label: "UI click 4", icon: "ads_click" },
        { value: "ui-click-5", label: "UI click 5", icon: "ads_click" },
        { value: "switch-13", label: "Switch 13", icon: "toggle_on" },
        { value: "switch-14", label: "Switch 14", icon: "toggle_on" },
        { value: "mouse-click", label: "Mouse click", icon: "mouse" },
        { value: "ocean-button", label: "Ocean button", icon: "radio_button_checked" }
    ]

    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool enabled: root.general.tickOn === true
    readonly property string sound: {
        const s = root.general.tickSound ?? "click-4"
        return root.sounds.some(x => x.value === s) ? s : "click-4"
    }
    readonly property string scope: {
        const s = root.general.tickFor ?? "both"
        return ["both", "volume", "brightness"].indexOf(s) >= 0 ? s : "both"
    }
    readonly property bool rising: (root.general.tickPitch ?? "rise") !== "fixed"
    readonly property int loudness: Math.max(0, Math.min(100, Number(root.general.tickLoudness ?? 70) || 0))
    readonly property string soundLabel: (root.sounds.find(x => x.value === root.sound) ?? root.sounds[0]).label

    readonly property string dir: Quickshell.shellDir + "/assets/ticks/"
    readonly property bool volumeOn: root.enabled && root.scope !== "brightness"
    readonly property bool brightnessOn: root.enabled && root.scope !== "volume"

    property real lastPlayed: 0
    property int volumeStep: -1
    property var volumeSink: null
    property bool armed: false
    property var brightnessSteps: ({})

    function set(patch) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, patch)
    }

    function play(level, force) {
        const now = Date.now()
        if (!force && now - root.lastPlayed < 35)
            return
        root.lastPlayed = now
        const idx = root.rising ? Math.round(Math.max(0, Math.min(1, level)) * 8) : 4
        Quickshell.execDetached(["paplay", "--client-name=nebula-ticks", "--stream-name=tick",
            "--volume=" + Math.round(root.loudness / 100 * 65536),
            root.dir + root.sound + "/" + idx + ".wav"])
    }

    function preview() {
        root.play(ServicePipewire.volume, true)
    }

    function onVolume() {
        const sink = ServicePipewire.sink
        const step = Math.round(ServicePipewire.volume * 20)
        if (sink !== root.volumeSink) {
            root.volumeSink = sink
            root.volumeStep = step
            root.armed = false
            armTimer.restart()
            return
        }
        if (step === root.volumeStep)
            return
        root.volumeStep = step
        if (root.armed && root.volumeOn)
            root.play(ServicePipewire.volume, false)
    }

    function onBrightness() {
        const m = ServiceBrightness.changedMonitor
        if (!m)
            return
        const key = m.screen?.name ?? ""
        const step = Math.round(m.brightness * 20)
        if (root.brightnessSteps[key] === step)
            return
        root.brightnessSteps[key] = step
        if (root.brightnessOn)
            root.play(m.brightness, false)
    }

    Timer {
        id: armTimer
        interval: 1500
        onTriggered: {
            root.volumeStep = Math.round(ServicePipewire.volume * 20)
            root.armed = true
        }
    }

    Connections {
        target: ServicePipewire
        function onVolumeChanged() { root.onVolume() }
        function onSinkChanged() { root.onVolume() }
    }

    Connections {
        target: ServiceBrightness
        function onBrightnessChanged() { root.onBrightness() }
    }

    Component.onCompleted: root.onVolume()
}
