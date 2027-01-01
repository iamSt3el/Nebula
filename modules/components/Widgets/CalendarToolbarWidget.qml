import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root

    configKey: "calendarToolbar"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 495)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.portrait || root.width < 300
    readonly property bool chipShown: !!cal.next && Math.max(root.width, root.height) >= (root.portrait ? 300 : 400)
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        Item {
            id: badge
            x: 12
            y: 12
            width: Math.min(card.width, card.height) - 24
            height: width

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
            id: chip
            visible: root.chipShown
            x: root.portrait ? 16 : card.width - width - 14
            y: root.portrait ? card.height - height - 16 : (card.height - height) / 2
            width: root.portrait ? card.width - 32 : chipRow.width + 26
            height: root.portrait ? chipRow.height + 24 : 44
            radius: 22
            color: Colors.surfaceContainerHigh

            Grid {
                id: chipRow
                x: root.portrait ? 4 : 12
                y: (chip.height - height) / 2
                columns: root.portrait ? 1 : 2
                spacing: root.portrait ? 4 : 6
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter

                MaterialIconSymbol {
                    content: "celebration"
                    iconSize: 17
                    fill: 1
                    customColor: Colors.primary
                }

                CustomText {
                    width: root.portrait ? chip.width - 8 : Math.min(implicitWidth, Math.round(card.width * 0.46) - 49)
                    horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                    wrapMode: root.portrait ? Text.WordWrap : Text.NoWrap
                    content: !cal.next ? "" : (root.portrait ? "" : cal.next.name + " ") + cal.when(cal.next.days)
                    size: root.portrait ? 11 : 13
                    weight: 600
                }
            }
        }

        Column {
            id: label
            readonly property real roomTop: badge.y + badge.height
            readonly property real roomBottom: root.chipShown ? chip.y : card.height - 12
            x: root.portrait ? 6 : badge.x + badge.width + 12
            y: root.portrait ? label.roomTop + (label.roomBottom - label.roomTop - height) / 2 : (card.height - height) / 2
            width: root.portrait ? card.width - 12 : (root.chipShown ? chip.x - 8 : card.width - 16) - x
            spacing: 1

            CustomText {
                width: parent.width
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.narrow || (root.chipShown && root.width < 500) ? cal.dayShort : cal.dayName
                family: root.display
                renderType: Text.QtRendering
                size: 24
                weight: 400
            }

            CustomText {
                width: parent.width
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.narrow ? cal.monthShort + " · W" + cal.week : cal.monthName + " · Week " + cal.week
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
