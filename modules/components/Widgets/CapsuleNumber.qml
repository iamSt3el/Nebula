import QtQuick

Text {
    id: root

    property real capHeight: 20
    property real maxWidth: 0
    property real centerX: 0
    property real centerY: 0

    x: root.centerX - ink.tightBoundingRect.x - ink.tightBoundingRect.width / 2
    y: root.centerY - root.baselineOffset - ink.tightBoundingRect.y - ink.tightBoundingRect.height / 2
    font.family: "Google Sans Flex"
    font.variableAxes: ({ "wght": 900, "ROND": 100, "opsz": 24 })
    font.pixelSize: Math.max(8, Math.round(root.capHeight / 0.72 * root.fit))
    renderType: Text.QtRendering

    readonly property real fit: root.maxWidth > 0 && widest.tightBoundingRect.width > 0
        ? Math.min(1, root.maxWidth / (widest.tightBoundingRect.width / 100 * root.capHeight / 0.72)) : 1

    TextMetrics {
        id: ink
        font: root.font
        text: root.text
    }

    TextMetrics {
        id: widest
        font.family: root.font.family
        font.variableAxes: root.font.variableAxes
        font.pixelSize: 100
        text: "00"
    }
}
