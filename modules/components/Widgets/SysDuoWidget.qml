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
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)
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
            x: 10
            y: 10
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
                    size: 12
                    weight: 600
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.mem + "%"
                    family: root.display
                    renderType: Text.QtRendering
                    size: 38
                    weight: 400
                    customColor: Colors.primaryText
                }
            }
        }

        Item {
            width: Math.round(root.side * 0.5)
            height: width
            x: card.width - width - 8
            y: card.height - height - 8

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                anchors.margins: -5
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
                    size: 11
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: sys.cpu + "%"
                    family: root.display
                    renderType: Text.QtRendering
                    size: 24
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
            }
        }
    }
}
