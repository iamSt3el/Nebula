import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "calendarMonthRing"
    tile: WidgetSizes.small
    defaultPos: Qt.point(1135, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        WidgetWavyGauge {
            anchors.fill: parent
            anchors.margins: 14
            progress: cal.day / cal.daysInMonth
        }

        Column {
            anchors.centerIn: parent
            spacing: 2

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: cal.daysLeft
                family: root.display
                renderType: Text.QtRendering
                size: 46
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: cal.daysLeft === 1 ? "day left" : "days left"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            content: cal.monthName.toUpperCase()
            size: 11
            weight: 600
            font.letterSpacing: 0.6
            customColor: Colors.surfaceVariantText
        }
    }
}
