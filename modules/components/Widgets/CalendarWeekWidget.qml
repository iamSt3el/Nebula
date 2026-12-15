import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "calendarWeek"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1025, 495)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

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
        id: card
        anchors.fill: parent
        radius: height / 2

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: track
            anchors.fill: parent
            anchors.margins: 16
            radius: height / 2
            color: Colors.surfaceContainerHigh

            readonly property real thumbSize: height - 12
            readonly property real thumbX: 6 + cal.mondayIndex / 6 * (width - thumbSize - 12)
            readonly property real fillW: thumbX + thumbSize + 6
            readonly property bool inside: track.width - track.fillW < labels.implicitWidth + 24
            readonly property bool fits: !inside || thumbX - 28 >= labels.implicitWidth

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: track.fillW
                height: parent.height
                radius: height / 2
                color: Colors.primaryContainer

                Behavior on width { SpatialAnim {} }
            }

            Column {
                id: labels
                x: track.inside ? 22 : track.fillW + 12
                opacity: track.fits ? 1 : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                CustomText {
                    content: root.title
                    size: 15
                    weight: 600
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceText
                }
                CustomText {
                    visible: !root.narrow
                    content: "Week " + cal.week
                    size: 12
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceVariantText
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                x: track.thumbX
                anchors.verticalCenter: parent.verticalCenter
                width: track.thumbSize
                height: width
                radius: width / 2
                color: Colors.primary

                Behavior on x { SpatialAnim {} }

                CustomText {
                    anchors.centerIn: parent
                    content: cal.dayShort
                    size: 14
                    weight: 700
                    customColor: Colors.primaryText
                }
            }
        }
    }
}
