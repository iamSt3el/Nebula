pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.utils

Item {
    id: root

    property string style: "veil"
    property bool preview: false
    property bool animated: !root.preview
    property bool bare: false

    readonly property int _sw: root.preview ? 640 : 1920
    readonly property int _sh: root.preview ? 360 : 1080
    readonly property int _blurMax: root.preview ? 24 : 64

    readonly property bool _veil: root.style === "veil"
    readonly property bool _window: root.style === "window" || root.style === "planet" || root.style === "pins" || root.style === "words"
    readonly property bool _carry: root.style === "carry"
    readonly property bool _flat: root.style === "flat"
    readonly property bool _dim: root.style === "dim"
    readonly property bool _sharp: root._veil || root._dim
    readonly property bool _plain: !root._flat && !root._window && !root.bare

    property real settle: root.animated && root._veil ? 1.06 : 1
    NumberAnimation on settle {
        running: root.animated && root._veil
        to: 1
        duration: 1800
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
    }

    Rectangle {
        anchors.fill: parent
        color: root._window || root.bare ? "transparent"
             : root._flat ? Colors.surface
             : "black"
    }

    component Wall: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: root._sw
        sourceSize.height: root._sh
        asynchronous: true
        cache: true
        scale: root.settle

        layer.enabled: !root._sharp
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1.0
            blurMax: root._blurMax
            autoPaddingEnabled: false
            saturation: root._carry ? 0.5 : 0.3
            brightness: root._carry ? (LockSession.light ? 0.22 : -0.38) : 0.0
        }
    }

    Wall {
        visible: root._plain
        source: root._plain ? WallpaperTheme.wallpaperScreen : ""
        layer.enabled: !root._sharp
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root._carry ? 1.15 : 1
            yScale: root._carry ? 1.15 : 1
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root._veil
        gradient: Gradient {
            GradientStop { position: 0.00; color: Qt.alpha(LockSession.shade, 0.30) }
            GradientStop { position: 0.18; color: Qt.alpha(LockSession.shade, 0.00) }
            GradientStop { position: 0.40; color: Qt.alpha(LockSession.shade, 0.00) }
            GradientStop { position: 0.64; color: Qt.alpha(LockSession.shade, 0.55) }
            GradientStop { position: 1.00; color: Qt.alpha(LockSession.shade, 0.92) }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root._dim
        color: Qt.alpha(LockSession.shade, LockSession.light ? 0.3 : 0.4)
    }
}
