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
    defaultPos: Qt.point(365, 165)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property var stats: [
        { k: "screen time", v: ServiceProfile.span(ServiceProfile.screenMs) },
        { k: root.width / root.k < 400 ? "commits" : ServiceProfile.commitsToday === 1 ? "commit today" : "commits today", v: String(ServiceProfile.commitsToday) },
        { k: "uptime", v: ServiceProfile.uptimeText }
    ]

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            anchors.topMargin: root.px(16)
            anchors.bottomMargin: root.px(14)
            spacing: root.px(8)

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(12)

                ProfileShapeAvatar {
                    Layout.preferredWidth: root.px(46)
                    Layout.preferredHeight: root.px(46)
                    shape: "cookie6"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    CustomText {
                        content: ServiceProfile.greeting
                        size: root.px(12)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: ServiceProfile.name
                        size: root.px(20)
                        weight: 400
                        family: root.display
                        renderType: Text.QtRendering
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    visible: !root.compact
                    spacing: 0

                    CustomText {
                        Layout.alignment: Qt.AlignRight
                        content: Qt.formatTime(new Date(ServiceProfile.now), "h:mm")
                        size: root.px(36)
                        weight: 400
                        family: root.display
                        renderType: Text.QtRendering
                    }

                    CustomText {
                        Layout.alignment: Qt.AlignRight
                        Layout.topMargin: root.px(-2)
                        content: Qt.formatTime(new Date(ServiceProfile.now), "AP") + " · " + Qt.formatDate(new Date(ServiceProfile.now), "ddd d MMM")
                        size: root.px(11)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            ColumnLayout {
                visible: root.compact
                Layout.fillWidth: true
                spacing: 0

                CustomText {
                    content: Qt.formatTime(new Date(ServiceProfile.now), "h:mm")
                    size: root.px(42)
                    weight: 400
                    family: root.display
                    renderType: Text.QtRendering
                }
                CustomText {
                    Layout.topMargin: root.px(-2)
                    content: Qt.formatTime(new Date(ServiceProfile.now), "AP") + " · " + Qt.formatDate(new Date(ServiceProfile.now), "ddd d MMM")
                    size: root.px(11)
                    weight: 600
                    customColor: Colors.surfaceVariantText
                }
            }

            ProfileFacts {
                visible: !root.compact || root.rows > 2
                Layout.fillWidth: true
                k: root.k
                tileHeight: 46
                list: root.compact
                facts: root.compact && root.rows < 4 ? root.stats.slice(0, 2) : root.stats
            }

            Item { Layout.fillHeight: true }

            Item {
                id: bar
                Layout.fillWidth: true
                implicitHeight: root.px(14)

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    radius: root.px(7)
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
                        radius: root.px(7)
                        color: index === ServiceProfile.timeline.length - 1 ? Colors.primary : Colors.primaryContainer
                    }
                }

                MaterialShapes.ShapeCanvas {
                    x: Math.round(ServiceProfile.dayFrac * bar.width - width / 2)
                    y: Math.round((bar.height - height) / 2)
                    width: root.px(24)
                    height: root.px(24)
                    roundedPolygon: ShapeLibrary.get("sunny")
                    color: Colors.tertiary
                }
            }

            Item {
                id: axis
                visible: !root.compact || root.rows > 2
                Layout.fillWidth: true
                Layout.topMargin: root.px(-2)
                implicitHeight: root.px(13)

                Repeater {
                    model: ["12 AM", "Noon", "12 AM"]

                    delegate: CustomText {
                        required property string modelData
                        required property int index
                        x: Math.max(0, Math.min(axis.width - width, index / 2 * axis.width - width / 2))
                        content: modelData
                        size: root.px(11)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
