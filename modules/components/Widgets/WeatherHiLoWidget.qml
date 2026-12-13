import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "weatherHiLo"
    tile: WidgetSizes.small
    defaultPos: Qt.point(365, 275)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property real side: Math.min(width, height)

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Item {
            id: big
            opacity: wx.ready ? 1 : 0
            x: 10
            y: 10
            width: Math.round(root.side * 0.7)
            height: width

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: "scallop"
                color: Colors.primary
            }

            Column {
                anchors.centerIn: parent

                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: "High"
                    size: 12
                    weight: 600
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: wx.hi + "°"
                    family: root.display
                    renderType: Text.QtRendering
                    size: 42
                    weight: 400
                    customColor: Colors.primaryText
                }
            }
        }

        Item {
            id: small
            opacity: wx.ready ? 1 : 0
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
                    content: "Low"
                    size: 11
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: wx.lo + "°"
                    family: root.display
                    renderType: Text.QtRendering
                    size: 26
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !wx.ready
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
