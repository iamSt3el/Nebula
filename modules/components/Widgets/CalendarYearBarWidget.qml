import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "calendarYearBar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 495)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(8, 1)
    backdropRadius: height / 2

    readonly property real gap: 3
    readonly property real grow: root.narrow ? 5 : 3.4

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: height / 2

        Row {
            id: bar
            anchors.fill: parent
            anchors.margins: 16
            spacing: root.gap

            readonly property real unit: (width - root.gap * 11) / (11 + root.grow)

            Repeater {
                model: 12

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: seg
                    required property int index

                    readonly property bool cur: seg.index === cal.monthIndex
                    readonly property bool past: seg.index < cal.monthIndex
                    readonly property real endR: bar.height / 2

                    width: seg.cur ? bar.unit * root.grow : bar.unit
                    height: bar.height
                    color: seg.cur ? Colors.primary : seg.past ? Colors.primaryContainer : Colors.surfaceContainerHigh
                    topLeftRadius: seg.cur || seg.index === 0 ? seg.endR : 6
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: seg.cur || seg.index === 11 ? seg.endR : 6
                    bottomRightRadius: topRightRadius

                    CustomText {
                        anchors.centerIn: parent
                        visible: seg.cur || bar.unit >= 14
                        content: seg.cur ? (seg.width >= 62 ? cal.monthShort + " " + cal.day : cal.day) : cal.monthNames[seg.index].charAt(0)
                        size: seg.cur ? 15 : 12
                        weight: seg.cur ? 700 : 600
                        customColor: seg.cur ? Colors.primaryText
                            : seg.past ? Colors.primaryContainerText : Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
