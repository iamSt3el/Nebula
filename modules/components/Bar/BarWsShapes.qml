import QtQuick
import qs.modules.utils
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

BarWsFace {
    id: shapes

    readonly property var cycle: ["cookie4", "clover4", "sunny", "cookie6", "softBurst", "cookie9", "flower", "cookie7"]
    hug: 24 * shapes.k
    pad: -0.5 * shapes.k
    cellW: i => 25 * shapes.k

    Repeater {
        model: shapes.track.count
        delegate: Item {
            id: cell
            required property int index
            readonly property var slot: shapes.track.slot(cell.index)
            readonly property real reach: 4.5 + 4 * cell.slot.occ
            readonly property int side: 2 * Math.round((cell.reach + (13.5 - cell.reach) * cell.slot.act) * shapes.k)
            readonly property real mid: shapes.mid(cell.index)
            opacity: shapes.track.clamp01(cell.slot.vis)

            MaterialShapes.ShapeCanvas {
                width: cell.side
                height: cell.side
                x: (shapes.turned ? shapes.cross / 2 : cell.mid) - width / 2
                y: (shapes.turned ? cell.mid : shapes.cross / 2) - height / 2
                rotation: 180 * cell.slot.act
                roundedPolygon: ShapeLibrary.get(cell.slot.active ? "cookie12" : shapes.cycle[cell.index % shapes.cycle.length])
                color: shapes.track.mix(cell.slot.dotTone, Colors.primary, cell.slot.lit)
            }

            BarWsNum {
                face: shapes
                mid: cell.mid
                size: 12
                text: cell.index + 1
                color: Colors.primaryText
                opacity: shapes.track.clamp01(cell.slot.act * 2 - 1)
            }
        }
    }
}
