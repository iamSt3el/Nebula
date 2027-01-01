import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root
    configKey: "profileShape"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(1135, 620)

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.px(12)
            spacing: 0

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: root.px(124)
                implicitHeight: root.px(124)

                Shape {
                    id: ring
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real frac: Math.max(0, Math.min(1, ServiceProfile.dayFrac))
                    readonly property real gapDeg: ring.frac > 0.01 && ring.frac < 0.99 ? 16 : 0

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Colors.surfaceContainerHighest
                        strokeWidth: root.px(6)
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: ring.width / 2; centerY: ring.width / 2; radiusX: root.px(57); radiusY: root.px(57)
                            startAngle: -90 + 360 * ring.frac + ring.gapDeg
                            sweepAngle: Math.max(0, 360 * (1 - ring.frac) - ring.gapDeg * 2)
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Colors.primary
                        strokeWidth: root.px(6)
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline {
                            path: {
                                const pts = []
                                const n = Math.max(2, Math.round(180 * ring.frac))
                                const span = Math.PI * 2 * ring.frac
                                for (let i = 0; i <= n; i++) {
                                    const t = span * i / n
                                    const r = root.px(57) + 2.4 * root.k * Math.sin(t * 14)
                                    pts.push(Qt.point(ring.width / 2 + r * Math.cos(t - Math.PI / 2), ring.width / 2 + r * Math.sin(t - Math.PI / 2)))
                                }
                                return pts
                            }
                        }
                    }
                }

                ProfileShapeAvatar {
                    anchors.centerIn: parent
                    width: root.px(100)
                    height: root.px(100)
                    shape: "cookie12"
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: root.px(8)
                spacing: root.px(6)

                CustomText {
                    content: Math.round(ServiceProfile.dayFrac * 100) + "%"
                    size: root.px(22)
                    weight: 400
                    family: SettingsConfig.general?.displayFont || "Titan One"
                    renderType: Text.QtRendering
                }

                CustomText {
                    Layout.alignment: Qt.AlignBaseline
                    content: "of " + Qt.formatDate(new Date(ServiceProfile.now), "dddd")
                    size: root.px(12)
                    weight: 600
                    customColor: Colors.surfaceVariantText
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
