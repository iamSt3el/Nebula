import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "calendarYearBar"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 495)
    backdropRadius: Math.min(width, height) / 2
    readonly property real gap: 3
    readonly property real grow: Math.max(root.width, root.height) < 300 ? 5 : 3.4

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Grid {
            id: bar
            anchors.fill: parent
            anchors.margins: 16
            columns: root.portrait ? 1 : 12
            spacing: root.gap
            readonly property real across: Math.min(width, height)
            readonly property real unit: (Math.max(width, height) - root.gap * 11) / (11 + root.grow)

            Repeater {
                model: 12

                Rectangle {
                    id: seg
                    required property int index
                    readonly property bool cur: seg.index === cal.monthIndex
                    readonly property bool past: seg.index < cal.monthIndex
                    readonly property real length: seg.cur ? bar.unit * root.grow : bar.unit
                    readonly property real capR: Math.min(bar.across, seg.length) / 2
                    readonly property real headR: seg.cur ? seg.capR : seg.index === 0 ? bar.across / 2 : Math.min(6, seg.capR)
                    readonly property real tailR: seg.cur ? seg.capR : seg.index === 11 ? bar.across / 2 : Math.min(6, seg.capR)
                    width: root.portrait ? bar.across : seg.length
                    height: root.portrait ? seg.length : bar.across
                    color: seg.cur ? Colors.primary : seg.past ? Colors.primaryContainer : Colors.surfaceContainerHigh
                    topLeftRadius: seg.headR
                    bottomLeftRadius: root.portrait ? seg.tailR : seg.headR
                    topRightRadius: root.portrait ? seg.headR : seg.tailR
                    bottomRightRadius: seg.tailR

                    CustomText {
                        anchors.centerIn: parent
                        visible: seg.cur || bar.unit >= (root.portrait ? 16 : 14)
                        content: seg.cur ? (root.portrait || seg.width >= 62 ? cal.monthShort + " " + cal.day : cal.day)
                            : cal.monthNames[seg.index].slice(0, root.portrait ? 3 : 1)
                        size: seg.cur ? (root.portrait ? 13 : 15) : 12
                        weight: seg.cur ? 700 : 600
                        customColor: seg.cur ? Colors.primaryText
                            : seg.past ? Colors.primaryContainerText : Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
