import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

WidgetHost {
    id: root
    configKey: "weatherSlots"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(915, 165)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(5, 3)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    property int sel: 0

    readonly property int diff: wx.tomorrow ? wx.tomorrow.hi - wx.hi : 0
    readonly property var slots: [
        {
            label: "Now",
            brief: "Now",
            shape: wx.shape,
            icon: wx.icon,
            temp: wx.now + "°",
            line1: wx.desc,
            line2: "Feels like " + wx.feels + "°"
        },
        {
            label: "Tonight",
            brief: "Night",
            shape: "cookie9",
            icon: wx.tonightLow ? wx.tonightLow.icon : "bedtime",
            temp: wx.tonightLow ? wx.tonightLow.temp + "°" : "--",
            line1: wx.tonightLow ? (wx.tonightLow.desc || "Overnight low") : "No data",
            line2: wx.tonightLow ? "Coolest around " + wx.tonightLow.label : ""
        },
        {
            label: "Tomorrow",
            brief: "Next",
            shape: "sunny",
            icon: wx.tomorrow ? wx.tomorrow.icon : "partly_cloudy_day",
            temp: wx.tomorrow ? wx.tomorrow.hi + "°" : "--",
            line1: wx.tomorrow ? (wx.tomorrow.desc || "Tomorrow") : "No data",
            line2: !wx.tomorrow ? ""
                : (root.diff === 0 ? "Same as today" : Math.abs(root.diff) + "° " + (root.diff < 0 ? "cooler" : "warmer"))
                  + ", low " + wx.tomorrow.lo + "°"
        }
    ]
    readonly property var cur: root.slots[root.sel]

    WeatherTileData {
        id: wx
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Row {
            id: tabs
            opacity: wx.ready ? 1 : 0
            x: 14
            y: 14
            width: parent.width - 28
            height: 40
            spacing: 3

            Repeater {
                model: (root.slots ?? []).length

                Rectangle {
                    id: tab
                    readonly property var entry: (root.slots ?? [])[tab.index] ?? ({})
                    required property int index

                    readonly property bool on: tab.index === root.sel
                    readonly property real inner: tabArea.pressed ? 4 : 8
                    readonly property real leftR: tab.on || tab.index === 0 ? 20 : tab.inner
                    readonly property real rightR: tab.on || tab.index === root.slots.length - 1 ? 20 : tab.inner

                    width: (tabs.width - tabs.spacing * (root.slots.length - 1)) / root.slots.length
                    height: tabs.height
                    color: tab.on ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: tab.leftR
                    bottomLeftRadius: tab.leftR
                    topRightRadius: tab.rightR
                    bottomRightRadius: tab.rightR

                    Behavior on color { EffectsColorAnim {} }
                    Behavior on topLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on topRightRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomRightRadius { SpatialAnim { speed: "fast" } }

                    CustomText {
                        anchors.centerIn: parent
                        content: root.narrow ? tab.entry.brief : tab.entry.label
                        size: 13
                        weight: 600
                        customColor: tab.on ? Colors.primaryText : Colors.surfaceText
                    }

                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        enabled: !root.lifted && !root.preview
                        visible: enabled
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sel = tab.index
                    }
                }
            }
        }

        Item {
            id: badge
            opacity: wx.ready ? 1 : 0
            x: root.narrow ? 16 : 20
            width: root.narrow ? 64 : 104
            height: width
            anchors.top: tabs.bottom
            anchors.topMargin: root.narrow ? 12 : Math.round((card.height - tabs.y - tabs.height - height) / 2)

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: root.cur.shape
                color: Colors.primary
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.cur.icon
                iconSize: Math.round(badge.width * 0.4)
                fill: 1
                customColor: Colors.primaryText
            }
        }

        Column {
            opacity: wx.ready ? 1 : 0
            anchors.left: badge.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: badge.verticalCenter
            spacing: 2

            CustomText {
                content: root.cur.temp
                family: root.display
                renderType: Text.QtRendering
                size: root.narrow ? 34 : 50
                weight: 400
            }
            CustomText {
                width: parent.width
                visible: !root.narrow
                content: root.cur.line1
                size: 15
                weight: 500
            }
            CustomText {
                width: parent.width
                visible: !root.narrow
                content: root.cur.line2
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.narrow
            x: 16
            width: parent.width - 32
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            content: root.cur.line1
            size: 13
            weight: 500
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
