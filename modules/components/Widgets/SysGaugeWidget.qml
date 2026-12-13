import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysGauge"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(1.5))
    defaultPos: Qt.point(1025, 605)
    resizable: true
    minSpan: Qt.size(2, 1.5)
    maxSpan: Qt.size(3, 2)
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
            y: card.height - 37
            width: 0
            height: 0

            readonly property real ring: Math.min(card.width / 2 - 26, card.height - 60)

            Repeater {
                model: root.segments

                Item {
                    id: tick
                    required property int index

                    rotation: -90 + (tick.index + 0.5) * 180 / root.segments

                    Rectangle {
                        x: -width / 2
                        y: -dial.ring - height / 2
                        width: Math.max(6, Math.PI * dial.ring / root.segments - 6)
                        height: 14
                        radius: 4
                        color: tick.index < root.lit ? Colors.primary : Colors.surfaceContainerHighest

                        Behavior on color { EffectsColorAnim {} }
                    }
                }
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.temp + "°"
                family: root.display
                renderType: Text.QtRendering
                size: 36
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.gpuTemp > 0 ? "CPU · GPU " + sys.gpuTemp + "°" : "CPU"
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
