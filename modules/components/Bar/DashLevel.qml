import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property string kind: "volume"
    property bool vertical: false
    property color base: Colors.surface
    readonly property var monitor: (ServiceBrightness.monitors ?? [])[0] ?? null
    readonly property bool volume: root.kind === "volume"
    readonly property real level: root.volume ? ServicePipewire.volume : (root.monitor?.brightness ?? 0)
    readonly property bool off: root.volume && ServicePipewire.muted
    readonly property bool roomy: slider.inactiveLen >= (root.vertical ? 38 : 52)

    function set(v) {
        if (root.volume)
            ServicePipewire.setVolume(v)
        else if (root.monitor)
            root.monitor.setBrightness(v)
    }

    implicitWidth: root.vertical ? 52 : 200
    implicitHeight: root.vertical ? 206 : 46

    ExpressiveSlider {
        id: slider
        anchors.fill: parent
        vertical: root.vertical
        value: root.level
        glyph: root.volume ? (root.off ? "volume_off" : "volume_up") : "light_mode"
        trackH: slider.cross
        handleLen: slider.cross + 6
        endDot: false
        accent: root.off ? Colors.outline : Colors.primary
        onAccent: root.off ? Colors.surface : Colors.primaryText
        track: root.base
        onTrack: Colors.surfaceText
        onMoved: v => root.set(v)
    }

    CustomText {
        readonly property real filledAt: root.vertical ? slider.trackLen - slider.activeLen : slider.activeLen
        x: root.vertical ? (root.width - implicitWidth) / 2
            : root.roomy ? root.width - implicitWidth - 16 : filledAt - implicitWidth - 14
        y: root.vertical ? (root.roomy ? 13 : filledAt + 12) : (root.height - implicitHeight) / 2
        content: root.off ? "Off" : Math.round(root.level * 100)
        size: 16
        weight: 800
        customColor: root.roomy ? slider.onTrack : slider.onAccent
    }
}
