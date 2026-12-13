import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "sysTemp"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(1))
    defaultPos: Qt.point(1685, 385)
    resizable: true
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(4, 1)
    backdropRadius: height / 2

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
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
                roundedPolygon: "sunny"
                color: Colors.primary
            }
            CustomText {
                anchors.centerIn: parent
                content: sys.temp + "°"
                family: root.display
                renderType: Text.QtRendering
                size: 22
                weight: 400
                customColor: Colors.primaryText
            }
        }

        Column {
            anchors.left: badge.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            CustomText {
                width: parent.width
                content: "CPU, " + sys.tempWord
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                visible: sys.gpuTemp > 0
                content: "GPU " + sys.gpuTemp + "°"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
