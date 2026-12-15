import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root

    configKey: "profileDay"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(2))
    resizable: true
    minSpan: Qt.size(4, 2)
    maxSpan: Qt.size(6, 2)
    defaultPos: Qt.point(365, 165)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property var stats: [
        { k: "screen time", v: ServiceProfile.span(ServiceProfile.screenMs) },
        { k: ServiceProfile.commitsToday === 1 ? "commit today" : "commits today", v: String(ServiceProfile.commitsToday) },
        { k: "uptime", v: ServiceProfile.uptimeText }
    ]

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            anchors.topMargin: 16
            anchors.bottomMargin: 14
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                ProfileShapeAvatar {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    shape: "cookie6"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    CustomText {
                        content: ServiceProfile.greeting
                        size: 12
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: ServiceProfile.name
                        size: 20
                        weight: 400
                        family: root.display
                        renderType: Text.QtRendering
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    spacing: 0

                    CustomText {
                        Layout.alignment: Qt.AlignRight
                        content: Qt.formatTime(new Date(ServiceProfile.now), "h:mm")
                        size: 36
                        weight: 400
                        family: root.display
                        renderType: Text.QtRendering
                    }

                    CustomText {
                        Layout.alignment: Qt.AlignRight
                        Layout.topMargin: -2
                        content: Qt.formatTime(new Date(ServiceProfile.now), "AP") + " · " + Qt.formatDate(new Date(ServiceProfile.now), "ddd d MMM")
                        size: 11
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            ProfileFacts {
                Layout.fillWidth: true
                tileHeight: 46
                facts: root.stats
            }

            Item { Layout.fillHeight: true }

            Item {
                id: bar
                Layout.fillWidth: true
                implicitHeight: 14

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    radius: 7
                    color: Colors.surfaceContainerHighest
                }

                Repeater {
                    model: ServiceProfile.timeline

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        x: modelData.x * bar.width
                        width: Math.max(6, modelData.w * bar.width)
                        height: bar.height
                        radius: 7
                        color: index === ServiceProfile.timeline.length - 1 ? Colors.primary : Colors.primaryContainer
                    }
                }

                MaterialShapes.ShapeCanvas {
                    x: Math.round(ServiceProfile.dayFrac * bar.width - width / 2)
                    y: Math.round((bar.height - height) / 2)
                    width: 24
                    height: 24
                    roundedPolygon: ShapeLibrary.get("sunny")
                    color: Colors.tertiary
                }
            }

            Item {
                id: axis
                Layout.fillWidth: true
                Layout.topMargin: -2
                implicitHeight: 13

                Repeater {
                    model: ["12 AM", "Noon", "12 AM"]

                    delegate: CustomText {
                        required property string modelData
                        required property int index
                        x: Math.max(0, Math.min(axis.width - width, index / 2 * axis.width - width / 2))
                        content: modelData
                        size: 11
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
