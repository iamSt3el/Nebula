import QtQuick
import qs.modules.utils

Rectangle {
    id: part

    property Item face: null
    property real mid: 0
    property real len: 0
    property real thick: 0
    property real off: 0
    property real startR: Math.min(part.len, part.thick) / 2
    property real endR: part.startR
    readonly property bool turned: !!part.face && part.face.turned
    readonly property real line: (part.face ? part.face.cross : 0) / 2 + part.off

    width: Math.max(0, part.turned ? part.thick : part.len)
    height: Math.max(0, part.turned ? part.len : part.thick)
    x: part.turned ? part.line - width / 2 : part.mid - width / 2
    y: part.turned ? part.mid - height / 2 : part.line - height / 2
    topLeftRadius: part.startR
    topRightRadius: part.turned ? part.startR : part.endR
    bottomLeftRadius: part.turned ? part.endR : part.startR
    bottomRightRadius: part.endR
    visible: opacity > 0.004

    Behavior on color {
        enabled: Colors.shifting
        ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic }
    }
}
