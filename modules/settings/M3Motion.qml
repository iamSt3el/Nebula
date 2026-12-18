import Quickshell
import QtQuick

pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root

    property string scheme: SettingsConfig.general.motionScheme ?? "expressive"
    readonly property bool expressive: root.scheme !== "standard"
    readonly property string speedName: SettingsConfig.general.motionSpeed ?? "normal"
    readonly property real speed: ({ relaxed: 1.35, normal: 1, quick: 0.7, off: 0 })[root.speedName] ?? 1

    function scaled(ms) {
        return Math.max(1, Math.round(ms * root.speed))
    }

    property QtObject spatial
    property QtObject effects
    property QtObject container
    property QtObject reveal
    property QtObject panel

    container: QtObject {
        readonly property int duration: root.scaled(360)
        readonly property int radiusDuration: root.scaled(200)
        readonly property int crossFadeDuration: root.scaled(210)
        readonly property var curve: [0.53, 0.47, 0.53, 1.06, 1, 1]
        readonly property var alphaOut: [0.0, 0.0, 0.8, 1.0, 1, 1]
        readonly property var alphaIn: [0.4, 0.0, 1.0, 1.0, 1, 1]
    }

    // A mode reveal that travels across the screen: one pass of light, no overshoot
    // (a sweep that bounces reads as a mistake), and leaving is about half as long.
    panel: QtObject {
        readonly property int openDuration: root.scaled(root.expressive ? 600 : 450)
        readonly property int closeDuration: root.scaled(380)
        readonly property var openCurve: root.expressive ? [0.38, 1.21, 0.22, 1.00, 1, 1]
                                                         : [0.2, 0.0, 0.0, 1.0, 1, 1]
        readonly property var closeCurve: [0.3, 0.0, 0.8, 0.15, 1, 1]
    }

    property QtObject morph
    property QtObject swap
    property QtObject hero

    morph: QtObject {
        readonly property int openDuration: root.scaled(500)
        readonly property int closeDuration: root.scaled(222)
        readonly property var curve: [0.2, 0, 0, 1, 1, 1]
    }

    swap: QtObject {
        readonly property int delay: root.scaled(120)
        readonly property int fadeDuration: root.scaled(240)
        readonly property int slideDuration: root.scaled(340)
        readonly property int outDuration: root.scaled(170)
        readonly property int shift: 36
        readonly property var inCurve: [0.2, 0, 0, 1, 1, 1]
        readonly property var outCurve: [0.3, 0, 0.8, 0.15, 1, 1]
    }

    hero: QtObject {
        readonly property int linger: 48
        readonly property real fadeFrom: 0.1
        readonly property real fadeSpan: 0.5
    }

    readonly property var emphasizedCurve: [0.05, 0, 0.133333, 0.06, 0.166666, 0.4,
                                            0.208333, 0.82, 0.25, 1, 1, 1]

    reveal: QtObject {
        readonly property int duration: root.scaled(760)
        readonly property int outDuration: root.scaled(340)
        readonly property real band: 0.45
        readonly property var curve: [0.2, 0.0, 0.0, 1.0, 1, 1]
    }

    spatial: QtObject {
        readonly property int fastDuration: root.scaled(root.expressive ? 350 : 220)
        readonly property int defaultDuration: root.scaled(root.expressive ? 500 : 315)
        readonly property int slowDuration: root.scaled(root.expressive ? 650 : 480)
        readonly property int moveDuration: root.scaled(450)

        readonly property var fastCurve:    root.expressive ? [0.42, 1.67, 0.21, 0.90, 1, 1]
                                                            : [0.25, 0.35, 0.11, 1.14, 1, 1]
        readonly property var defaultCurve: root.expressive ? [0.38, 1.21, 0.22, 1.00, 1, 1]
                                                            : [0.25, 0.35, 0.11, 1.14, 1, 1]
        readonly property var slowCurve:    root.expressive ? [0.39, 1.29, 0.35, 0.98, 1, 1]
                                                            : [0.25, 0.35, 0.11, 1.14, 1, 1]
    }

    effects: QtObject {
        readonly property int fastDuration: root.scaled(150)
        readonly property int defaultDuration: root.scaled(230)
        readonly property int slowDuration: root.scaled(325)
        readonly property var curve: [0.24, 0.36, 0.10, 1.10, 1, 1]
    }

    function spatialDuration(speed) {
        if (speed === "move") return root.spatial.moveDuration
        if (speed === "fast") return root.spatial.fastDuration
        if (speed === "slow") return root.spatial.slowDuration
        return root.spatial.defaultDuration
    }

    function spatialCurve(speed) {
        if (speed === "move") return root.emphasizedCurve
        if (speed === "fast") return root.spatial.fastCurve
        if (speed === "slow") return root.spatial.slowCurve
        return root.spatial.defaultCurve
    }

    readonly property var springs: root.expressive
        ? { fast: [0.6, 800], "default": [0.8, 380], slow: [0.8, 200],
            fastEffects: [1, 3800], effects: [1, 1600], slowEffects: [1, 800] }
        : { fast: [0.9, 1400], "default": [0.9, 700], slow: [0.9, 300],
            fastEffects: [1, 3800], effects: [1, 1600], slowEffects: [1, 800] }

    function springSpec(speed) {
        const sp = root.springs[speed] ?? root.springs["default"]
        const s = Math.max(0.05, root.speed)
        return { damping: sp[0], stiffness: sp[1] / (s * s) }
    }

    function effectsDuration(speed) {
        if (speed === "fast") return root.effects.fastDuration
        if (speed === "slow") return root.effects.slowDuration
        return root.effects.defaultDuration
    }
}
