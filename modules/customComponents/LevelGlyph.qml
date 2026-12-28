import QtQuick
import qs.modules.utils
import qs.modules.settings

Item {
    id: root

    property string kind: "waves"
    property bool sun: false
    property real level: 0
    property bool muted: false
    property bool headphones: false
    property real size: 20
    property color ink: Colors.surfaceText
    property color ground: Colors.surface
    property real spin: 0

    readonly property real u: root.size / 20
    readonly property real shown: root.muted ? 0 : Math.max(0, Math.min(1, root.level))
    readonly property bool badge: root.kind === "badge"
    readonly property bool waves: root.kind === "waves"
    readonly property bool plain: root.waves && (root.sun || root.muted || !root.headphones)
    readonly property color dim: root.mix(0.44)
    readonly property color faint: root.mix(0.26)

    readonly property string face: root.sun ? "sun" : root.muted ? "speakerOff" : root.headphones ? "headphones" : "speaker"
    readonly property string mass: root.badge ? (root.sun ? "flower" : "disc")
        : root.sun ? "sunBig" : root.muted ? "speakerBigOff" : root.headphones ? "headphones" : "speakerBig"

    function mix(a) {
        return Qt.tint(root.ground, Qt.alpha(root.ink, a))
    }

    implicitWidth: root.size
    implicitHeight: root.size

    Behavior on spin { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

    LevelShape {
        visible: root.plain
        u: root.u
        symbol: root.face
        color: root.muted ? root.mix(0.56) : root.ink
        markColor: root.sun || root.muted ? root.ink : root.mix(0.26 + 0.74 * Math.min(1, root.shown * 2))
        farColor: root.sun ? root.faint : root.mix(0.26 + 0.74 * Math.max(0, root.shown * 2 - 1))
        lit: Math.ceil(root.shown * 8 - 0.001)
    }

    LevelShape {
        visible: !root.plain
        u: root.u
        symbol: root.mass
        color: root.dim
        angle: root.badge ? 0 : root.spin
    }

    Item {
        id: fillClip
        property real cut: root.size * root.shown
        visible: !root.plain && root.shown > 0
        y: root.size - fillClip.cut
        width: root.size
        height: fillClip.cut
        clip: true
        Behavior on cut { SpatialAnim { speed: "fast" } }

        LevelShape {
            y: -fillClip.y
            u: root.u
            symbol: root.mass
            color: root.ink
            angle: root.badge ? 0 : root.spin
        }
    }

    LevelShape {
        visible: root.badge
        x: (root.sun ? 4 : root.muted || !root.headphones ? 3.9 : 3.7) * root.u
        y: (root.sun ? 4 : 3.7) * root.u
        u: root.u * (root.sun ? 0.6 : 0.63)
        symbol: root.face
        color: root.ground
        angle: root.sun ? root.spin : 0
    }

    LevelShape {
        visible: root.kind === "symbol" && root.muted && !root.sun
        u: root.u
        symbol: "slash"
        weight: 5.4
        color: root.ground
    }

    LevelShape {
        visible: root.kind === "symbol" && root.muted && !root.sun
        u: root.u
        symbol: "slash"
        color: root.ink
    }
}
