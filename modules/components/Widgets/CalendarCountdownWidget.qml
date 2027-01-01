import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "calendarCountdown"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(915, 605)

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
            y: root.px(12)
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
                    size: root.px(44)
                    weight: 400
                    lineHeight: 0.95
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: cal.next && cal.next.days === 1 ? "day" : "days"
                    size: root.px(12)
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
            anchors.margins: root.px(12)
            anchors.bottomMargin: root.px(14)
            spacing: 1

            CustomText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: cal.next ? "to " + cal.next.name : ""
                size: root.px(14)
                weight: 500
            }
            CustomText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                content: cal.next ? cal.shortDate(cal.next.date) : ""
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !cal.next
            width: parent.width - root.px(32)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            content: "No more holidays this year"
            size: root.px(13)
            weight: 600
            customColor: Colors.outline
        }
    }
}
