import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property real value: 0
    property bool vertical: false
    property bool muted: false
    property bool interactive: true
    property string glyph: ""
    property real wheelStep: 0.05
    property bool endDot: true

    property color accent: Colors.primary
    property color onAccent: Colors.primaryText
    property color track: Colors.secondaryContainer
    property color onTrack: Colors.secondaryContainerText

    readonly property color activeColor: root.muted ? Qt.alpha(Colors.surfaceText, 0.38) : root.accent
    readonly property color onActive: root.muted ? Qt.alpha(Colors.surfaceText, 0.38) : root.onAccent
    readonly property color inactiveColor: root.muted ? Qt.alpha(Colors.surfaceText, 0.12) : root.track
    readonly property color onInactive: root.muted ? Qt.alpha(Colors.surfaceText, 0.38) : root.onTrack

    signal moved(real value)

    readonly property real level: Math.max(0, Math.min(1, root.value))
    property real shown: root.level
    Behavior on shown { SpatialAnim { speed: "fast" } }

    readonly property real cross: root.vertical ? root.width : root.height
    readonly property real trackLen: root.vertical ? root.height : root.width
    property real trackH: Math.max(8, root.cross - 4)
    property real handleLen: root.cross + 4
    readonly property real handleW: 4
    readonly property real gap: 4
    readonly property real outer: root.trackH / 2
    readonly property real inside: 4
    readonly property real crossOff: (root.cross - root.trackH) / 2
    readonly property real valueAt: Math.max(0, Math.min(1, root.shown)) * root.trackLen
    readonly property real activeLen: Math.max(0, root.valueAt - root.handleW / 2 - root.gap)
    readonly property real inactiveLen: Math.max(0, root.trackLen - root.valueAt - root.handleW / 2 - root.gap)
    readonly property real iconSize: Math.round(root.trackH / 2)
    readonly property real iconPad: (root.trackH - root.iconSize) / 2
    readonly property bool iconInActive: root.activeLen >= root.trackH
    readonly property bool iconInInactive: !root.iconInActive && root.inactiveLen >= root.trackH + root.iconSize

    implicitWidth: root.vertical ? 48 : 200
    implicitHeight: root.vertical ? 200 : 48

    function emit(v) {
        root.moved(Math.max(0, Math.min(1, v)))
    }

    function levelAt(px, py) {
        if (root.trackLen <= 0)
            return root.level
        return root.vertical ? (root.trackLen - py) / root.trackLen : px / root.trackLen
    }

    Rectangle {
        visible: root.activeLen > 1
        x: root.vertical ? root.crossOff : 0
        y: root.vertical ? root.trackLen - root.activeLen : root.crossOff
        width: root.vertical ? root.trackH : root.activeLen
        height: root.vertical ? root.activeLen : root.trackH
        color: root.activeColor
        topLeftRadius: root.vertical ? root.inside : root.outer
        topRightRadius: root.inside
        bottomLeftRadius: root.outer
        bottomRightRadius: root.vertical ? root.outer : root.inside
    }

    Rectangle {
        visible: root.inactiveLen > 1
        x: root.vertical ? root.crossOff : root.trackLen - root.inactiveLen
        y: root.vertical ? 0 : root.crossOff
        width: root.vertical ? root.trackH : root.inactiveLen
        height: root.vertical ? root.inactiveLen : root.trackH
        color: root.inactiveColor
        topLeftRadius: root.vertical ? root.outer : root.inside
        topRightRadius: root.outer
        bottomLeftRadius: root.inside
        bottomRightRadius: root.vertical ? root.inside : root.outer
    }

    Rectangle {
        visible: root.endDot && root.inactiveLen > root.trackH
        width: 5
        height: 5
        radius: 2.5
        x: root.vertical ? (root.width - 5) / 2 : root.trackLen - root.outer - 2.5
        y: root.vertical ? root.outer - 2.5 : (root.height - 5) / 2
        color: root.activeColor
    }

    Rectangle {
        x: root.vertical ? (root.width - root.handleLen) / 2 : root.valueAt - root.handleW / 2
        y: root.vertical ? root.trackLen - root.valueAt - root.handleW / 2 : (root.height - root.handleLen) / 2
        width: root.vertical ? root.handleLen : root.handleW
        height: root.vertical ? root.handleW : root.handleLen
        radius: root.handleW / 2
        color: root.activeColor
    }

    MaterialIconSymbol {
        visible: root.glyph !== "" && (root.iconInActive || root.iconInInactive)
        width: root.iconSize
        height: root.iconSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        content: root.glyph
        iconSize: root.iconSize
        fill: 1
        customColor: root.iconInActive ? root.onActive : root.onInactive
        readonly property real at: root.iconInActive ? root.iconPad : root.valueAt + root.handleW / 2 + root.gap + root.iconPad
        x: root.vertical ? (root.width - root.iconSize) / 2 : at
        y: root.vertical ? root.trackLen - at - root.iconSize : (root.height - root.iconSize) / 2
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: mouse => root.emit(root.levelAt(mouse.x, mouse.y))
        onPositionChanged: mouse => {
            if (pressed)
                root.emit(root.levelAt(mouse.x, mouse.y))
        }
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (d !== 0)
                root.emit(root.level + (d > 0 ? root.wheelStep : -root.wheelStep))
        }
    }
}
