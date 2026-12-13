import QtQuick
import qs.modules.services
import "calendarMath.js" as CalMath

Item {
    id: root

    property bool preview: false

    visible: false

    readonly property var now: {
        ServiceClock.date
        return new Date()
    }

    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July",
                                       "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    readonly property int day: root.now.getDate()
    readonly property int monthIndex: root.now.getMonth()
    readonly property int year: root.now.getFullYear()
    readonly property int weekday: root.now.getDay()
    readonly property int mondayIndex: (root.weekday + 6) % 7
    readonly property string dayName: root.dayNames[root.weekday]
    readonly property string dayShort: root.dayName.slice(0, 3)
    readonly property string monthName: root.monthNames[root.monthIndex]
    readonly property string monthShort: root.monthName.slice(0, 3)
    readonly property int week: CalMath.isoWeek(root.now)
    readonly property int daysInMonth: new Date(root.year, root.monthIndex + 1, 0).getDate()
    readonly property int daysLeft: root.daysInMonth - root.day
    readonly property int toWeekend: Math.max(0, 5 - root.mondayIndex)

    readonly property var upcoming: CalMath.upcomingHolidays(ServiceClock.holidayData, root.now, 4)
    readonly property var next: root.upcoming.length > 0 ? root.upcoming[0] : null

    function when(days) {
        return days === 1 ? "tomorrow" : "in " + days + " days"
    }

    function shortDate(d) {
        return root.dayNames[d.getDay()].slice(0, 3) + " " + d.getDate() + " " + root.monthNames[d.getMonth()].slice(0, 3)
    }
}
