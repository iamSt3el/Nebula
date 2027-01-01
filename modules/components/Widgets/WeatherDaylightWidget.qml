import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "weatherDaylight"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 165)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.portrait || root.width < 300

    readonly property bool known: wx.riseMin >= 0 && wx.setMin > wx.riseMin
    readonly property bool night: wx.night
    readonly property int dayLen: Math.max(1, wx.setMin - wx.riseMin)
    readonly property int nightLen: Math.max(1, 1440 - root.dayLen)
    readonly property int sinceSet: wx.nowMin >= wx.setMin ? wx.nowMin - wx.setMin : wx.nowMin + 1440 - wx.setMin
    readonly property real progress: !root.known ? 0
        : Math.max(0, Math.min(1, root.night ? root.sinceSet / root.nightLen : (wx.nowMin - wx.riseMin) / root.dayLen))
    readonly property int remaining: root.night ? root.nightLen - root.sinceSet : wx.setMin - wx.nowMin

    function span(min) {
        const h = Math.floor(min / 60), m = min % 60
        return h > 0 ? h + " h " + m + " m" : m + " m"
    }

    readonly property string title: (root.narrow ? "" : root.night ? "Sunrise " : "Sunset ") + wx.clock12(root.night ? wx.riseMin : wx.setMin)
    readonly property string sub: root.night ? root.span(root.remaining) + " until sunrise" : root.span(root.remaining) + " of light left"

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        WidgetTrack {
            anchors.fill: parent
            anchors.margins: 16
            visible: wx.ready && root.known
            portrait: root.portrait
            progress: root.progress
            title: root.title
            sub: root.sub
            thumbIcon: root.night ? "bedtime" : "light_mode"
            thumbIconSize: 26
            endIcon: root.night ? "light_mode" : "bedtime"
        }

        CustomText {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 16)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: !(wx.ready && root.known)
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
