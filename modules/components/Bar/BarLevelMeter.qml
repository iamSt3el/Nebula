pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: m

    property string mode: "ring"
    property real value: 0
    property string icon: ""
    property string label: ""
    property bool off: false
    property bool upright: false
    property bool numberInside: false
    property string size: "regular"
    property real iconPx: 18
    property color tone: Colors.primary
    property color onTone: Colors.primaryText

    readonly property bool capsule: m.mode === "capsule"
    readonly property color lit: m.off ? Colors.error : m.tone
    readonly property color onLit: m.off ? Colors.errorText : m.onTone
    readonly property color ink: m.off ? Colors.error : Colors.surfaceText
    property real shown: m.off ? 0 : Math.max(0, Math.min(1, m.value))
    Behavior on shown { SpatialAnim {} }

    readonly property real ringSize: 2 * Math.round(m.iconPx * 1.56 / 2)
    readonly property real ringW: Math.max(2.5, m.iconPx * 0.195)
    readonly property real ringR: (m.ringSize - m.ringW) / 2 - 0.5
    readonly property real capH: 2 * Math.round(m.iconPx * 1.45 / 2)
    readonly property bool wordy: m.size !== "compact"
    readonly property real capW: Math.round(m.capH * (m.size === "compact" ? 1.5 : m.size === "wide" ? 2.9 : 2.25))
    readonly property bool digits: m.numberInside && !m.off

    implicitWidth: m.capsule ? (m.upright ? m.capH : m.capW) : m.ringSize
    implicitHeight: m.capsule ? (m.upright ? Math.round(m.capH * (m.wordy ? 1.7 : 1.3)) : m.capH) : m.ringSize

    Shape {
        anchors.centerIn: parent
        width: m.ringSize
        height: m.ringSize
        visible: !m.capsule
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Colors.surfaceContainerHighest
            strokeWidth: m.ringW
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: m.ringSize / 2
                centerY: m.ringSize / 2
                radiusX: m.ringR
                radiusY: m.ringR
                startAngle: 135
                sweepAngle: 270
            }
        }

        ShapePath {
            strokeColor: m.shown > 0.004 ? m.lit : "transparent"
            strokeWidth: m.ringW
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: m.ringSize / 2
                centerY: m.ringSize / 2
                radiusX: m.ringR
                radiusY: m.ringR
                startAngle: 135
                sweepAngle: 270 * Math.max(0.004, m.shown)
            }
        }
    }

    MaterialIconSymbol {
        anchors.centerIn: parent
        visible: !m.capsule && !m.digits
        content: m.icon
        iconSize: Math.round(m.iconPx * 0.78)
        fill: 1
        customColor: m.ink
    }

    CustomText {
        anchors.centerIn: parent
        visible: !m.capsule && m.digits
        content: m.label
        size: Math.round(m.iconPx * (m.label.length > 2 ? 0.5 : 0.6))
        weight: 700
        customColor: m.ink
    }

    ClippingRectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        visible: m.capsule
        radius: Math.min(width, height) / 2
        color: Colors.surfaceContainerHighest

        Face {
            tint: m.ink
        }

        Item {
            id: level
            clip: true
            x: 0
            y: m.upright ? m.height - level.height : 0
            width: m.upright ? m.width : m.width * m.shown
            height: m.upright ? m.height * m.shown : m.height

            Rectangle {
                anchors.fill: parent
                color: m.lit
            }

            Face {
                y: -level.y
                tint: m.onLit
            }
        }
    }

    component Face: Item {
        id: face

        property color tint: Colors.surfaceText

        width: m.width
        height: m.height

        GridLayout {
            anchors.centerIn: parent
            columns: m.upright ? 1 : -1
            columnSpacing: Math.round(m.iconPx * 0.22)
            rowSpacing: 0

            MaterialIconSymbol {
                Layout.alignment: Qt.AlignHCenter
                content: m.icon
                iconSize: Math.round(m.iconPx * 0.89)
                fill: 1
                customColor: face.tint
            }

            CustomText {
                Layout.alignment: Qt.AlignHCenter
                visible: m.wordy
                content: m.label
                size: Math.round(m.iconPx * 0.67)
                weight: 700
                customColor: face.tint
            }
        }
    }
}
