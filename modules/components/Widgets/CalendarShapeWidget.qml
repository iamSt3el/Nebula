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
    design: Qt.size(200, 200)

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
            id: box
            anchors.centerIn: parent
            width: Math.min(parent.width, root.side * 1.55)
            height: Math.min(parent.height, root.side * 1.55)
        }

        Item {
            x: box.x + root.px(10)
            y: box.y + root.px(10)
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
                size: root.px(68)
                weight: 400
                customColor: Colors.primaryText
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            x: box.x + box.width - width - root.px(7)
            y: box.y + box.height - height - root.px(7)
            width: pillText.implicitWidth + root.px(42)
            height: root.px(52)
            radius: height / 2
            color: Colors.surface

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                anchors.margins: root.px(5)
                radius: height / 2
                color: Colors.secondaryContainer

                CustomText {
                    id: pillText
                    anchors.centerIn: parent
                    content: (cal.dayShort + " · " + cal.monthShort).toUpperCase()
                    size: root.px(14)
                    weight: 700
                    font.letterSpacing: 0.4
                    customColor: Colors.secondaryContainerText
                }
            }
        }
    }
}
