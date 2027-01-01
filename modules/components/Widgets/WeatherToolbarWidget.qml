import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "weatherToolbar"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 165)
    backdropRadius: Math.min(width, height) / 2

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        WidgetToolbar {
            anchors.fill: parent
            opacity: wx.ready ? 1 : 0
            shape: wx.shape
            icon: wx.icon
            value: wx.now + "°"
            title: wx.desc
            sub: "Feels like " + wx.feels + "°"
            facts: [{ icon: "arrow_upward", value: wx.hi + "°", ink: Colors.primary },
                    { icon: "arrow_downward", value: wx.lo + "°", ink: Colors.surfaceVariantText }]
        }

        CustomText {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 16)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: !wx.ready
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
