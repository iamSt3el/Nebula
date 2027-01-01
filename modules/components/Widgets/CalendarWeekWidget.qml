import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "calendarWeek"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1025, 495)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.portrait || root.width < 400
    readonly property bool weekend: cal.mondayIndex >= 5
    readonly property string title: root.narrow
        ? (root.weekend ? "Weekend" : cal.toWeekend + (cal.toWeekend === 1 ? " day" : " days"))
        : root.weekend ? "It's the weekend"
        : cal.toWeekend === 1 ? "Weekend tomorrow" : "Weekend in " + cal.toWeekend + " days"

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        WidgetTrack {
            anchors.fill: parent
            anchors.margins: 16
            portrait: root.portrait
            downward: true
            preferInside: false
            progress: cal.mondayIndex / 6
            title: root.title
            sub: !root.narrow || root.weekend ? "Week " + cal.week : root.portrait ? "to the weekend" : "to weekend"
            thumbText: cal.dayShort
        }
    }
}
