import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "clock"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(3))
    defaultPos: Qt.point(100, 100)
    backdrop: false
    outlined: false

    readonly property bool alignLeft: SettingsConfig.widgets.clockAlignLeft ?? false
    readonly property int _align: root.alignLeft ? Text.AlignLeft : Text.AlignRight
    readonly property string _family: SettingsConfig.general.defaultFont ?? "Rubik"

    readonly property bool side: !root.compact && root.cols > root.rows
    readonly property bool low: root.compact && root.rows < 3
    leastK: 0.4
    design: root.side ? Qt.size(356, 200) : root.low ? Qt.size(188, 292) : Qt.size(188, 316)

    ClockParts { id: t }

    optionsComponent: Component {
        ClockOptions { rows: [{ key: "clockAlignLeft", label: "Align left", sub: "Hug the left edge instead of the right", def: false }] }
    }

    component Row2: MotionEnter {
        property string value: ""
        property color tone: t.ink
        width: parent.width
        dx: (root.alignLeft ? -1 : 1) * 40
        dy: 0
        animated: !root.preview

        RollText {
            width: parent.width
            horizontalAlignment: root._align
            text: parent.value
            color: parent.tone
            family: root._family
            pixelSize: root.px(128)
            weight: 700
            letterSpacing: -6 * root.k
            lineHeight: 0.84
            animated: !root.preview
        }
    }

    ClockLift {
        anchors.fill: parent

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.px(4)
            anchors.rightMargin: root.px(4)
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.px(-40)

            Row2 { visible: !root.side; value: t.hourPad; delay: 60 }
            Row2 { visible: !root.side; value: t.minute; tone: t.accent; delay: 160 }

            Row {
                visible: root.side
                anchors.right: root.alignLeft ? undefined : parent.right
                spacing: root.px(14)

                Row2 { width: root.px(162); value: t.hourPad; delay: 60 }
                Row2 { width: root.px(162); value: t.minute; tone: t.accent; delay: 160 }
            }

            MotionEnter {
                visible: t.showDate
                width: parent.width
                delay: 320
                dy: 12
                animated: !root.preview

                Column {
                    width: parent.width
                    topPadding: root.px(58)
                    CustomText {
                        visible: !root.low && !root.side
                        width: parent.width
                        horizontalAlignment: root._align
                        content: t.weekday
                        customColor: t.ink
                        size: root.px(16)
                        weight: 600
                    }
                    CustomText {
                        width: parent.width
                        horizontalAlignment: root._align
                        content: (root.side ? t.weekday + ", " : root.low ? t.weekday.slice(0, 3) + " " : "") + t.day + " " + t.month
                        size: root.px(16)
                        weight: 500
                        customColor: t.inkVariant
                    }
                }
            }
        }
    }
}
