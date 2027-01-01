import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysGauge"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(2))
    defaultPos: Qt.point(1025, 605)
    readonly property int segments: 11
    readonly property real level: Math.max(0, Math.min(1, (sys.temp - 30) / 65))
    readonly property int lit: sys.temp > 0 ? Math.max(1, Math.round(root.level * root.segments)) : 0

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        Item {
            id: dial
            anchors.horizontalCenter: parent.horizontalCenter
            y: card.height - root.px(37) - lift
            width: 0
            height: 0

            readonly property real ring: Math.min(card.width / 2 - root.px(26), card.height - root.px(60))
            readonly property real lift: Math.max(0, (card.height - root.px(60) - ring) / 2)

            Repeater {
                model: root.segments

                Item {
                    id: tick
                    required property int index

                    rotation: -90 + (tick.index + 0.5) * 180 / root.segments

                    Rectangle {
                        x: -width / 2
                        y: -dial.ring - height / 2
                        width: Math.max(6, Math.PI * dial.ring / root.segments - root.px(6))
                        height: root.px(14)
                        radius: root.px(4)
                        color: tick.index < root.lit ? Colors.primary : Colors.surfaceContainerHighest

                        Behavior on color { EffectsColorAnim {} }
                    }
                }
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(16) + dial.lift

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.temp + "°"
                family: root.display
                renderType: Text.QtRendering
                size: root.px(36)
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.gpuTemp > 0 ? "CPU · GPU " + sys.gpuTemp + "°" : "CPU"
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
