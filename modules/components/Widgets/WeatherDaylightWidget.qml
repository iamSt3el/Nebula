import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "weatherDaylight"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(585, 165)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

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
        id: card
        anchors.fill: parent
        radius: height / 2

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: track
            visible: wx.ready && root.known
            anchors.fill: parent
            anchors.margins: 16
            radius: height / 2
            color: Colors.surfaceContainerHigh

            readonly property real thumbSize: height - 12
            readonly property real thumbX: 6 + root.progress * (width - thumbSize - 12)
            readonly property real fillW: thumbX + thumbSize + 6
            readonly property bool inside: fillW - thumbSize - 12 >= labels.implicitWidth + 28
            readonly property bool fits: inside || width - fillW - 36 >= labels.implicitWidth

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: track.fillW
                height: parent.height
                radius: height / 2
                color: Colors.primaryContainer

                Behavior on width { SpatialAnim {} }
            }

            Column {
                id: labels
                x: track.inside ? 22 : track.fillW + 12
                opacity: track.fits ? 1 : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                CustomText {
                    content: root.title
                    size: 15
                    weight: 600
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceText
                }
                CustomText {
                    visible: !root.narrow
                    content: root.sub
                    size: 12
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceVariantText
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                x: track.thumbX
                anchors.verticalCenter: parent.verticalCenter
                width: track.thumbSize
                height: width
                radius: width / 2
                color: Colors.primary

                Behavior on x { SpatialAnim {} }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: root.night ? "bedtime" : "light_mode"
                    iconSize: 26
                    fill: 1
                    customColor: Colors.primaryText
                }
            }

            MaterialIconSymbol {
                visible: track.width - track.fillW >= 24
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                content: root.night ? "light_mode" : "bedtime"
                iconSize: 16
                fill: 1
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: !(wx.ready && root.known)
            content: ServiceWeather.hasError ? "No weather" : "Loading…"
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
