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

    configKey: "profileMachine"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(915, 400)

    readonly property var facts: [
        { k: "uptime", v: ServiceProfile.uptimeText },
        { k: "packages", v: ServiceProfile.packages > 0 ? String(ServiceProfile.packages) : "—" },
        { k: "kernel", v: ServiceProfile.kernel.split("-")[0] || "—" }
    ]
    readonly property var swatches: [
        { shape: "circle", color: Colors.primary },
        { shape: "cookie4", color: Colors.primaryContainer },
        { shape: "sunny", color: Colors.secondary },
        { shape: "cookie6", color: Colors.secondaryContainer },
        { shape: "clover4", color: Colors.tertiaryContainer },
        { shape: "burst", color: Colors.error },
        { shape: "cookie9", color: Colors.outline },
        { shape: "pentagon", color: Colors.surfaceContainerHighest }
    ]

    readonly property var shownSwatches: root.swatches.slice(0, root.compact ? 6 : 8)

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            spacing: root.px(12)

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(12)

                Item {
                    implicitWidth: root.px(48)
                    implicitHeight: root.px(48)

                    MaterialShapes.ShapeCanvas {
                        anchors.fill: parent
                        rotation: 45
                        roundedPolygon: ShapeLibrary.get("cookie4")
                        color: Colors.primaryContainer
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "terminal"
                        iconSize: root.px(22)
                        customColor: Colors.primaryContainerText
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    CustomText {
                        Layout.fillWidth: true
                        content: ServiceProfile.user + "@" + (ServiceProfile.host || "localhost")
                        size: root.px(root.compact ? 13 : 15)
                        weight: 800
                        elide: Text.ElideRight
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: ServiceProfile.osShort + " · " + ServiceProfile.desktop + (root.compact ? "" : " · " + ServiceProfile.shell)
                        size: root.px(11)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                        elide: Text.ElideRight
                    }
                }
            }

            ProfileFacts {
                Layout.fillWidth: true
                k: root.k
                valueSize: 16
                list: root.compact
                facts: root.compact && root.rows < 3 ? root.facts.slice(0, 1) : root.facts
            }

            Item { Layout.fillHeight: true }

            Item {
                id: swatchRow
                Layout.fillWidth: true
                implicitHeight: root.px(22)

                Repeater {
                    model: root.shownSwatches

                    delegate: MaterialShapes.ShapeCanvas {
                        required property var modelData
                        required property int index
                        x: Math.round(index * (swatchRow.width - width) / (root.shownSwatches.length - 1))
                        width: root.px(22)
                        height: root.px(22)
                        roundedPolygon: ShapeLibrary.get(modelData.shape)
                        color: modelData.color
                    }
                }
            }
        }
    }
}
