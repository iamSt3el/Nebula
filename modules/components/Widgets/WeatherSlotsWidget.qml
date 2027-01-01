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
            x: root.px(14)
            y: root.px(14)
            width: parent.width - root.px(28)
            height: root.px(40)
            spacing: root.px(3)

            Repeater {
                model: (root.slots ?? []).length

                Rectangle {
                    id: tab
                    readonly property var entry: (root.slots ?? [])[tab.index] ?? ({})
                    required property int index

                    readonly property bool on: tab.index === root.sel
                    readonly property real inner: root.px(tabArea.pressed ? 4 : 8)
                    readonly property real leftR: tab.on || tab.index === 0 ? root.px(20) : tab.inner
                    readonly property real rightR: tab.on || tab.index === root.slots.length - 1 ? root.px(20) : tab.inner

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
                        content: root.compact ? tab.entry.brief : tab.entry.label
                        size: root.px(13)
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
            readonly property real top0: tabs.y + tabs.height
            x: root.portrait ? (card.width - width) / 2 : root.px(root.compact ? 16 : 20)
            y: root.portrait ? top0 + Math.max(root.px(10), (card.height - top0 - height - root.px(8) - facts.height) / 2)
                : root.compact ? top0 + root.px(12) : top0 + Math.round((card.height - top0 - height) / 2)
            width: root.px(root.portrait ? 100 : root.compact ? 64 : 104)
            height: width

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
            id: facts
            x: root.portrait ? root.px(12) : badge.x + badge.width + root.px(16)
            y: root.portrait ? badge.y + badge.height + root.px(8) : badge.y + (badge.height - height) / 2
            width: card.width - x - root.px(root.portrait ? 12 : 14)
            spacing: root.px(2)

            CustomText {
                width: parent.width
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.temp
                family: root.display
                renderType: Text.QtRendering
                size: root.px(root.portrait ? 42 : root.compact ? 34 : 50)
                weight: 400
            }
            CustomText {
                width: parent.width
                visible: root.portrait || !root.compact
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.line1
                size: root.px(15)
                weight: 500
            }
            CustomText {
                width: parent.width
                visible: root.portrait || !root.compact
                horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                content: root.cur.line2
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.compact && !root.portrait
            x: root.px(16)
            width: parent.width - root.px(32)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(14)
            content: root.cur.line1
            size: root.px(13)
            weight: 500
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
