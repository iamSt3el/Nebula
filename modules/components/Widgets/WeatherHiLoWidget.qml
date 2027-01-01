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
    design: Qt.size(200, 200)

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
            id: box
            anchors.centerIn: parent
            width: Math.min(parent.width, root.side * 1.55)
            height: Math.min(parent.height, root.side * 1.55)
        }

        Item {
            id: big
            opacity: wx.ready ? 1 : 0
            x: box.x + root.px(10)
            y: box.y + root.px(10)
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
                    size: root.px(12)
                    weight: 600
                    customColor: Colors.primaryText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: wx.hi + "°"
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(42)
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
                    content: "Low"
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.secondaryContainerText
                }
                CustomText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: wx.lo + "°"
                    family: root.display
                    renderType: Text.QtRendering
                    size: root.px(26)
                    weight: 400
                    customColor: Colors.secondaryContainerText
                }
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !wx.ready
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: root.px(13)
            weight: 600
            customColor: Colors.outline
        }
    }
}
