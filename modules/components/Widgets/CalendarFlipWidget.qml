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
    design: Qt.size(200, 200)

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
            x: root.px(12)
            y: root.px(12)
            width: parent.width - root.px(24)
            height: root.px(44)
            color: Colors.primary
            topLeftRadius: root.px(18)
            topRightRadius: root.px(18)
            bottomLeftRadius: root.px(8)
            bottomRightRadius: root.px(8)

            CustomText {
                anchors.centerIn: parent
                content: cal.monthName.toUpperCase()
                size: root.px(13)
                weight: 700
                font.letterSpacing: 1.2
                customColor: Colors.primaryText
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: root.px(12)
            anchors.top: top.bottom
            anchors.topMargin: root.px(4)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(12)
            width: parent.width - root.px(24)
            color: Colors.surfaceContainerHigh
            topLeftRadius: root.px(8)
            topRightRadius: root.px(8)
            bottomLeftRadius: root.px(18)
            bottomRightRadius: root.px(18)

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.day
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(74)
                    weight: 400
                    lineHeight: 0.95
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.dayName
                    size: root.px(13)
                    customColor: Colors.surfaceVariantText
                }
            }
        }
    }
}
