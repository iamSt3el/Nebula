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
    tile: WidgetSizes.small
    defaultPos: Qt.point(1135, 620)

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 0

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 124
                implicitHeight: 124

                Shape {
                    id: ring
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real frac: Math.max(0, Math.min(1, ServiceProfile.dayFrac))
                    readonly property real gapDeg: ring.frac > 0.01 && ring.frac < 0.99 ? 16 : 0

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Colors.surfaceContainerHighest
                        strokeWidth: 6
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 62; centerY: 62; radiusX: 57; radiusY: 57
                            startAngle: -90 + 360 * ring.frac + ring.gapDeg
                            sweepAngle: Math.max(0, 360 * (1 - ring.frac) - ring.gapDeg * 2)
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Colors.primary
                        strokeWidth: 6
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline {
                            path: {
                                const pts = []
                                const n = Math.max(2, Math.round(180 * ring.frac))
                                const span = Math.PI * 2 * ring.frac
                                for (let i = 0; i <= n; i++) {
                                    const t = span * i / n
                                    const r = 57 + 2.4 * Math.sin(t * 14)
                                    pts.push(Qt.point(62 + r * Math.cos(t - Math.PI / 2), 62 + r * Math.sin(t - Math.PI / 2)))
                                }
                                return pts
                            }
                        }
                    }
                }

                ProfileShapeAvatar {
                    anchors.centerIn: parent
                    width: 100
                    height: 100
                    shape: "cookie12"
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 8
                spacing: 6

                CustomText {
                    content: Math.round(ServiceProfile.dayFrac * 100) + "%"
                    size: 22
                    weight: 400
                    family: SettingsConfig.general?.displayFont || "Titan One"
                    renderType: Text.QtRendering
                }

                CustomText {
                    Layout.alignment: Qt.AlignBaseline
                    content: "of " + Qt.formatDate(new Date(ServiceProfile.now), "dddd")
                    size: 12
                    weight: 600
                    customColor: Colors.surfaceVariantText
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
