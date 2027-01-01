import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false

    readonly property bool showLabel: SettingsConfig.widgets.clockLabel ?? true
    readonly property string _display: "Fira Sans Condensed"

    readonly property bool full: root.width / root.height > 1.8 && root.cols > 3
    leastK: 0.4
    design: root.full ? Qt.size(416, 196) : root.compact ? Qt.size(172, 342) : Qt.size(332, 200)

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { rows: [{ key: "clockLabel", label: "Label", sub: "\"Local time\" above the numerals", def: true }] }
    }

    ClockLift {
        anchors.fill: parent

        MotionEnter {
            visible: root.showLabel || (!root.full && t.showDate)
            x: root.px(4)
            y: root.px(10)
            delay: 300
            dy: -10
            animated: !root.preview

            CustomText {
                content: (root.full || !t.showDate ? "Local time" + (t.ampm !== "" ? " · " + t.ampm : "")
                    : t.weekday.slice(0, 3) + " " + t.day + " " + t.month.slice(0, 3) + (t.ampm !== "" && !root.compact ? " · " + t.ampm : "")).toUpperCase()
                size: root.px(root.compact ? 17 : 13)
                weight: 600
                font.letterSpacing: 2.4
                customColor: t.inkVariant
            }
        }

        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: root.px(4)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(4)
            spacing: root.px(18)

            Item {
                Layout.preferredWidth: timeText.implicitWidth
                Layout.preferredHeight: timeText.implicitHeight * (root.compact ? 2 : 1) - (root.compact ? root.px(30) : 0)
                clip: true

                RollText {
                    visible: root.compact
                    y: timeText.implicitHeight - root.px(30)
                    text: t.minute
                    family: root._display
                    pixelSize: root.px(150)
                    weight: 800
                    letterSpacing: -3 * root.k
                    lineHeight: 0.8
                    color: t.ink
                    travel: root.px(90)
                    animated: !root.preview
                }

                RollText {
                    id: timeText
                    text: root.compact ? t.hourPad : t.time
                    family: root._display
                    pixelSize: root.px(150)
                    weight: 800
                    letterSpacing: -3 * root.k
                    lineHeight: 0.8
                    color: t.accent
                    travel: root.px(90)
                    animated: !root.preview

                    property real rise: root.preview ? 0 : 1
                    transform: Translate { y: timeText.rise * timeText.implicitHeight }
                    SequentialAnimation {
                        running: !root.preview
                        PauseAnimation { duration: 80 }
                        NumberAnimation { target: timeText; property: "rise"; to: 0; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    }
                }
            }

            MotionEnter {
                visible: t.showDate && root.full
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: root.px(8)
                delay: 420
                dx: -16
                dy: 0
                animated: !root.preview

                Column {
                    Text {
                        text: t.day
                        color: t.ink
                        font.family: root._display
                        font.pixelSize: root.px(54)
                        font.weight: 800
                        lineHeight: 0.9
                        renderType: Text.QtRendering
                    }
                    CustomText { content: t.weekday; size: root.px(14); weight: 600; customColor: t.inkVariant }
                    CustomText { content: t.month; size: root.px(14); weight: 600; customColor: t.inkVariant }
                }
            }
        }
    }
}
