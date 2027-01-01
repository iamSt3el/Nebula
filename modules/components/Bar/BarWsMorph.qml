import QtQuick
import qs.modules.utils
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

BarWsFace {
    id: mo

    readonly property var shapes: ["cookie4", "sunny", "cookie6", "clover4", "softBurst",
                                   "cookie9", "flower", "pentagon", "cookie7", "gem"]
    readonly property real head: mo.at(mo.track.pos)

    Repeater {
        model: mo.track.count
        delegate: BarWsPart {
            id: dot
            required property int index
            readonly property var slot: mo.track.slot(dot.index)
            face: mo
            mid: mo.mid(dot.index)
            len: (4.6 + 3.4 * dot.slot.occ) * mo.k
            thick: len
            color: dot.slot.dotTone
            opacity: mo.track.clamp01(dot.slot.vis)
                * (1 - mo.track.presence * (1 - mo.track.clamp01((Math.abs(dot.mid - mo.head) / mo.k - 9) / 6)))
        }
    }

    MaterialShapes.ShapeCanvas {
        readonly property int side: 2 * Math.round(13 * mo.k)
        width: side
        height: side
        x: (mo.turned ? mo.cross / 2 : mo.head) - width / 2
        y: (mo.turned ? mo.head : mo.cross / 2) - height / 2
        visible: opacity > 0.004
        opacity: mo.track.presence
        rotation: mo.track.pos * 45
        roundedPolygon: ShapeLibrary.get(mo.shapes[mo.track.index % mo.shapes.length])
        color: Colors.primary
        animation: SpatialAnim { speed: "default" }
    }

    BarWsNum {
        face: mo
        mid: mo.head
        size: 12
        text: mo.track.label
        color: Colors.primaryText
        opacity: mo.track.presence
    }
}
