import QtQuick
import qs.modules.utils
import qs.modules.settings

Text {
    id: num

    property Item face: null
    property real mid: 0
    property real off: 0
    property real size: 13
    property bool strong: true
    readonly property bool turned: !!num.face && num.face.turned
    readonly property real line: (num.face ? num.face.cross : 0) / 2 + num.off

    x: (num.turned ? num.line : num.mid) - width / 2
    y: (num.turned ? num.mid : num.line) - height / 2
    visible: opacity > 0.004
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    renderType: Text.NativeRendering
    font.family: Appearance.fontFamily
    font.pixelSize: Math.round(num.size * (num.face ? num.face.k : 1) * Appearance.fontScale)
    font.weight: num.strong ? 700 : 500
    font.features: { "tnum": 1 }
    color: Colors.surfaceText

    Behavior on color {
        enabled: Colors.shifting
        ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic }
    }
}
