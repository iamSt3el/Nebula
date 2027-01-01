import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "sysDuo"
    tile: WidgetSizes.small
    defaultPos: Qt.point(365, 165)
    design: Qt.size(200, 200)
    readonly property real side: Math.min(width, height)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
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
            width: Math.round(root.side * 0.7)
            height: width

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "clover4"
                color: Colors.primary
            }
            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "Memory"
                    size: root.px(12)
                    weight: 600
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.mem + "%"
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(38)
                    weight: 400
                    customColor: Colors.primaryText
                }
            }
        }

        Item {
            width: Math.round(root.side * 0.5)
            height: width
            x: box.x + box.width - width - root.px(8)
            y: box.y + box.height - height - root.px(8)

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                anchors.margins: root.px(-5)
                roundedPolygon: "cookie9"
                color: Colors.surface
            }
            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "cookie9"
                color: Colors.secondaryContainer
            }
            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "CPU"
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.cpu + "%"
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(24)
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
            }
        }
    }
}
