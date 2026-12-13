import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "weatherRange"
    tile: WidgetSizes.small
    defaultPos: Qt.point(145, 275)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property real spanDeg: Math.max(1, wx.hi - wx.lo)

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        WidgetWavyGauge {
            opacity: wx.ready ? 1 : 0
            anchors.fill: parent
            anchors.margins: 14
            progress: (wx.now - wx.lo) / root.spanDeg
        }

        Column {
            opacity: wx.ready ? 1 : 0
            anchors.centerIn: parent
            spacing: 2

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: wx.now + "°"
                family: root.display
                renderType: Text.QtRendering
                size: 46
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: "of " + wx.lo + "° to " + wx.hi + "°"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            opacity: wx.ready ? 1 : 0
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            content: "TODAY"
            size: 11
            weight: 600
            font.letterSpacing: 0.6
            customColor: Colors.surfaceVariantText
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
