pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.settings

Item {
    id: root

    property string time: "00:00"
    property real strength: 1
    property bool raised: false
    property bool animated: true
    readonly property string family: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property int pixelSize: Math.max(8, Math.floor(Math.min(root.width * 0.262, root.height * 0.463, root.width * 73 / Math.max(1, probe.tightBoundingRect.width))))
    readonly property real _k: root.pixelSize / 100

    signal changed(real x, real y)

    TextMetrics {
        id: probe
        font.family: root.family
        font.pixelSize: 100
        text: "00:00"
    }

    Row {
        id: row
        x: Math.round((root.width - width) / 2)
        y: Math.round(root.height * 0.475 - glyph.baselineOffset - (probe.tightBoundingRect.y + probe.tightBoundingRect.height / 2) * root._k)
        spacing: root.pixelSize * 0.028
        Behavior on x { enabled: root.animated && root.raised; NumberAnimation { duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] } }

        Repeater {
            model: root.time.length

            delegate: Text {
                id: digit
                required property int index
                readonly property string wanted: root.time.charAt(digit.index)
                property real up: root.animated ? 0 : 1

                text: ""
                color: Qt.rgba(1, Math.max(0, Math.min(1, digit.up * root.strength * 0.7)), 0, 1)
                font.family: root.family
                font.pixelSize: root.pixelSize
                renderType: Text.CurveRendering

                function push() {
                    digit.text = digit.wanted
                    lift.restart()
                }

                Component.onCompleted: {
                    digit.text = digit.wanted
                    if (root.animated && root.raised)
                        lift.start()
                }
                onWantedChanged: {
                    if (!root.animated || !root.raised)
                        digit.text = digit.wanted
                    else if (digit.text !== digit.wanted)
                        sink.restart()
                }

                Connections {
                    target: root
                    function onRaisedChanged() {
                        if (root.raised && root.animated)
                            digit.push()
                    }
                }

                NumberAnimation {
                    id: lift
                    target: digit
                    property: "up"
                    to: 1
                    duration: 800
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1]
                }
                SequentialAnimation {
                    id: sink
                    NumberAnimation { target: digit; property: "up"; to: 0; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1] }
                    ScriptAction {
                        script: {
                            root.changed(row.x + digit.x + digit.width / 2, root.height * 0.475)
                            digit.push()
                        }
                    }
                }
            }
        }
    }

    Text {
        id: glyph
        visible: false
        text: "0"
        font.family: root.family
        font.pixelSize: root.pixelSize
    }
}
