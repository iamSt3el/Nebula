import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

Item {
    id: root

    property string itemId: ""
    property real contentWidth: 0
    property real contentHeight: 0
    property real barH: 0
    property bool shown: false
    property bool turned: false
    property bool far: false
    property color fill: Colors.surface
    property string shapeOverride: ""
    property real shapeInset: 0
    property bool hovered: false
    property bool held: false
    property real grow: 1
    readonly property color tone: root.hovered && root.shapeOverride === "" ? Colors.primaryContainer : root.fill

    readonly property real plateH: BarLayout.plateH(root.itemId, root.barH)
    readonly property real plateW: BarLayout.plateW(root.itemId, root.contentWidth, root.contentHeight, root.barH)
    readonly property string shapeName: root.shapeOverride !== "" ? root.shapeOverride
        : BarLayout.plateShape(root.itemId, root.contentWidth, root.contentHeight)
    readonly property real angle: BarLayout.itemStyle(root.itemId, "rotate", 0)
    readonly property real shadowSize: BarLayout.shadowReach
    readonly property real shadowAlpha: BarLayout.shadowAlpha
    readonly property real shadowLift: root.far ? -BarLayout.shadowLift : BarLayout.shadowLift
    readonly property real edgeW: KindleMode.outlines ? KindleMode.edge : 0

    visible: opacity > 0.01 && !root.held
    opacity: root.shown ? 1 : 0
    Behavior on opacity {
        EffectsAnim { speed: "fast" }
    }

    component Shade: MultiEffect {
        property bool across: false
        shadowEnabled: root.shadowSize > 0
        shadowColor: Qt.alpha(BarLayout.shadowTone, Math.min(1, root.shadowAlpha * 1.6))
        shadowBlur: 1
        blurMax: Math.max(1, Math.round(root.shadowSize))
        shadowHorizontalOffset: across ? root.shadowLift : 0
        shadowVerticalOffset: across ? 0 : root.shadowLift
    }

    Rectangle {
        anchors.centerIn: parent
        width: root.plateW * root.grow
        height: root.grow === 1 ? root.plateH : Math.min(root.plateH, width * Math.max(1, root.plateH / Math.max(1, root.plateW)))
        visible: root.shapeName === "" && width >= 1
        radius: BarLayout.plateRadius(root.itemId, root.plateH)
        color: root.tone
        border.width: root.edgeW
        border.color: Colors.outline
        layer.enabled: visible && root.shadowSize > 0
        layer.effect: Shade {}

        Behavior on color {
            EffectsColorAnim {}
        }
    }

    Loader {
        anchors.centerIn: parent
        width: root.plateH * Math.min(1.04, root.grow)
        height: width
        active: root.shapeName !== "" && root.shapeInset <= 0
        visible: active
        transform: Matrix4x4 {
            matrix: root.turned ? Qt.matrix4x4(0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) : Qt.matrix4x4()
        }
        sourceComponent: MaterialShapes.ShapeCanvas {
            color: root.tone
            borderWidth: root.edgeW
            borderColor: Colors.outline
            roundedPolygon: ShapeLibrary.get(root.shapeName) ?? ShapeLibrary.get("circle")
            angle: root.angle
            layer.enabled: root.shadowSize > 0
            layer.effect: Shade { across: root.turned }

            Behavior on color {
                EffectsColorAnim {}
            }
        }
    }
}
