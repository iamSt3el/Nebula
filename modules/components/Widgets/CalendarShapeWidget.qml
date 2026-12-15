import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "calendarShape"
    tile: WidgetSizes.small
    defaultPos: Qt.point(145, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property real side: Math.min(width, height)

    CalendarNowData {
        id: cal
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Item {
            x: 10
            y: 10
            width: Math.round(root.side * 0.78)
            height: width

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "cookie6"
                color: Colors.primary
            }

            CustomText {
                anchors.centerIn: parent
                content: cal.day
                family: root.display
                renderType: Text.QtRendering
                size: 68
                weight: 400
                customColor: Colors.primaryText
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: card.width - width - 7
            y: card.height - height - 7
            width: pillText.implicitWidth + 42
            height: 52
            radius: height / 2
            color: Colors.surface

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                anchors.margins: 5
                radius: height / 2
                color: Colors.secondaryContainer

                CustomText {
                    id: pillText
                    anchors.centerIn: parent
                    content: (cal.dayShort + " · " + cal.monthShort).toUpperCase()
                    size: 14
                    weight: 700
                    font.letterSpacing: 0.4
                    customColor: Colors.secondaryContainerText
                }
            }
        }
    }
}
