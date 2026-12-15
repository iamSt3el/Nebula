import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.customComponents
import "../../customComponents/LogoMotion.js" as Motion

Item {
    id: pill

    property var hb: null
    property real p: 0
    property point anchor: Qt.point(0, 0)
    property real areaW: 0
    property real areaH: 0
    property bool built: false
    property bool bare: false
    property string label: ""
    property Component face: null

    readonly property real swap: Motion.seg(pill.p, 0.44, 0.56)
    readonly property real rise: Motion.emph(Motion.seg(pill.p, 0.56, 0.8))
    readonly property real shrink: Motion.emph(Motion.seg(pill.p, 0.84, 0.94))
    readonly property real gone: Motion.accel(Motion.seg(pill.p, 0.93, 1))
    readonly property real labelW: Math.max(170, pillWord.implicitWidth + 56)
    readonly property real w0: pill.hb ? pill.hb.w : pill.labelW
    readonly property real h0: pill.hb ? pill.hb.h : 40
    readonly property real ph: Motion.lerp(pill.h0, 40, pill.rise) * (1 - pill.gone)
    readonly property real pw: Math.max(pill.ph, Motion.lerp(Motion.lerp(pill.w0, pill.labelW, pill.rise), 40, pill.shrink) * (1 - pill.gone))
    readonly property real rad: Motion.lerp(pill.hb ? pill.hb.radius : 20, pill.ph / 2, pill.rise)

    x: Motion.lerp(pill.anchor.x, pill.areaW / 2, pill.rise) - pill.pw / 2
    y: Motion.lerp(pill.anchor.y, pill.areaH / 2, pill.rise) - pill.ph / 2
    width: pill.pw
    height: pill.ph
    visible: pill.built && pill.ph > 0.5
    clip: true

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        radius: pill.rad
        color: Colors.surface
        visible: !pill.bare
        opacity: pill.hb ? Math.min(1, pill.swap * 4) : pill.swap
    }

    Loader {
        anchors.fill: parent
        active: pill.hb !== null && pill.face !== null
        sourceComponent: ClippingRectangle {
            radius: pill.rad
            color: "transparent"
            opacity: 1 - Motion.seg(pill.swap, 0, 0.45)
            visible: opacity > 0.01

            Loader {
                anchors.fill: parent
                sourceComponent: pill.face
            }
        }
    }

    CustomText {
        id: pillWord
        anchors.centerIn: parent
        content: pill.label
        size: 15
        weight: 500
        customColor: Colors.surfaceText
        visible: !pill.bare
        opacity: Motion.seg(pill.p, 0.6, 0.68) * (1 - Motion.seg(pill.p, 0.82, 0.87))
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.centerIn: parent
        width: 10
        height: 10
        radius: 5
        color: Colors.primary
        opacity: pill.shrink * (1 - pill.gone)
    }
}
