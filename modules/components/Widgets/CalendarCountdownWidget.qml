import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "calendarCountdown"
    tile: WidgetSizes.small
    defaultPos: Qt.point(915, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(3, 3)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Item {
            id: badge
            visible: !!cal.next
            y: 12
            width: Math.round(Math.min(card.width, card.height) * 0.64)
            height: width
            anchors.horizontalCenter: parent.horizontalCenter

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "softBurst"
                color: Colors.primary
            }

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.next ? cal.next.days : ""
                    family: root.display
                    renderType: Text.QtRendering
                    size: 44
                    weight: 400
                    lineHeight: 0.95
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.next && cal.next.days === 1 ? "day" : "days"
                    size: 12
                    weight: 600
                    customColor: Colors.primaryText
                }
            }
        }

        Column {
            visible: !!cal.next
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 12
            anchors.bottomMargin: 14
            spacing: 1

            CustomText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: cal.next ? "to " + cal.next.name : ""
                size: 14
                weight: 500
            }
            CustomText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: cal.next ? cal.shortDate(cal.next.date) : ""
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !cal.next
            width: parent.width - 32
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            content: "No more holidays this year"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
