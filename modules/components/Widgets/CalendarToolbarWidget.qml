import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "calendarToolbar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 495)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: height / 2

        Item {
            id: badge
            x: 12
            width: card.height - 24
            height: width
            anchors.verticalCenter: parent.verticalCenter

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "cookie12"
                color: Colors.primary
            }

            CustomText {
                anchors.centerIn: parent
                content: cal.day
                family: root.display
                renderType: Text.QtRendering
                size: 28
                weight: 400
                customColor: Colors.primaryText
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: chip
            visible: !!cal.next && root.width >= 400
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: chipRow.width + 26
            height: 44
            radius: 22
            color: Colors.surfaceContainerHigh

            Row {
                id: chipRow
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "celebration"
                    iconSize: 17
                    fill: 1
                    customColor: Colors.primary
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.round(card.width * 0.46) - 49)
                    content: cal.next ? cal.next.name + " " + cal.when(cal.next.days) : ""
                    size: 13
                    weight: 600
                }
            }
        }

        Column {
            anchors.left: badge.right
            anchors.leftMargin: 12
            anchors.right: chip.visible ? chip.left : parent.right
            anchors.rightMargin: chip.visible ? 8 : 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            CustomText {
                width: parent.width
                content: root.narrow ? cal.dayShort : cal.dayName
                family: root.display
                renderType: Text.QtRendering
                size: 24
                weight: 400
            }
            CustomText {
                width: parent.width
                content: root.narrow ? cal.monthShort + " · W" + cal.week : cal.monthName + " · Week " + cal.week
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
