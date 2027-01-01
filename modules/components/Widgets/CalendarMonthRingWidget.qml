import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "calendarMonthRing"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(1135, 605)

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
            anchors.margins: root.px(14)
            progress: cal.day / cal.daysInMonth
        }

        Column {
            anchors.centerIn: parent
            spacing: root.px(2)

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: cal.daysLeft
                family: root.display
                renderType: Text.QtRendering
                size: root.px(46)
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: cal.daysLeft === 1 ? "day left" : "days left"
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(12)
            content: cal.monthName.toUpperCase()
            size: root.px(11)
            weight: 600
            font.letterSpacing: 0.6
            customColor: Colors.surfaceVariantText
        }
    }
}
