import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "calendarFlip"
    tile: WidgetSizes.small
    defaultPos: Qt.point(365, 605)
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

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: top
            x: 12
            y: 12
            width: parent.width - 24
            height: 44
            color: Colors.primary
            topLeftRadius: 18
            topRightRadius: 18
            bottomLeftRadius: 8
            bottomRightRadius: 8

            CustomText {
                anchors.centerIn: parent
                content: cal.monthName.toUpperCase()
                size: 13
                weight: 700
                font.letterSpacing: 1.2
                customColor: Colors.primaryText
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: 12
            anchors.top: top.bottom
            anchors.topMargin: 4
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            width: parent.width - 24
            color: Colors.surfaceContainerHigh
            topLeftRadius: 8
            topRightRadius: 8
            bottomLeftRadius: 18
            bottomRightRadius: 18

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.day
                    family: root.display
                    renderType: Text.QtRendering
                    size: 74
                    weight: 400
                    lineHeight: 0.95
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.dayName
                    size: 13
                    customColor: Colors.surfaceVariantText
                }
            }
        }
    }
}
