import QtQuick

Text {
    id: root

    property rect box: Qt.rect(0, 0, 100, 100)
    property bool holdColon: false
    readonly property int colonAt: root.text.indexOf(":")
    readonly property real colonX: root.box.width * (root.colonAt === 1 ? 1.25 / 3.5 : 0.5)
    readonly property string shape: root.text.replace(/[0-9]/g, "0")
    readonly property real room: root.box.width / root.px * 100
    readonly property real px: Math.max(8, Math.round(root.box.height / 0.716))
    readonly property int axis: root.room <= slim.tightBoundingRect.width ? 25
        : root.room <= mid.tightBoundingRect.width
            ? Math.floor(25 + 75 * (root.room - slim.tightBoundingRect.width) / Math.max(1, mid.tightBoundingRect.width - slim.tightBoundingRect.width))
            : Math.min(151, Math.floor(100 + 51 * (root.room - mid.tightBoundingRect.width) / Math.max(1, wide.tightBoundingRect.width - mid.tightBoundingRect.width)))
    readonly property real squeeze: slim.tightBoundingRect.width > 0 ? Math.min(1, root.room / slim.tightBoundingRect.width) : 1

    function axes(w) {
        return { "wght": 820, "ROND": 100, "opsz": 144, "wdth": w }
    }

    x: Math.round(root.holdColon && root.colonAt > 0
        ? root.box.x + root.colonX - head.advanceWidth - colon.advanceWidth / 2
        : root.box.x + (root.box.width - ink.tightBoundingRect.width) / 2 - ink.tightBoundingRect.x)
    y: Math.round(root.box.y + (root.box.height - ink.tightBoundingRect.height) / 2 - ink.tightBoundingRect.y - root.baselineOffset)
    font.family: "Google Sans Flex"
    font.variableAxes: root.axes(root.axis)
    font.pixelSize: Math.max(8, Math.floor(root.px * root.squeeze))
    renderType: Text.NativeRendering

    TextMetrics { id: ink; font: root.font; text: root.text }
    TextMetrics { id: head; font: root.font; text: root.colonAt > 0 ? root.text.slice(0, root.colonAt) : "" }
    TextMetrics { id: colon; font: root.font; text: ":" }
    TextMetrics { id: slim; font.family: root.font.family; font.variableAxes: root.axes(25); font.pixelSize: 100; text: root.shape }
    TextMetrics { id: mid; font.family: root.font.family; font.variableAxes: root.axes(100); font.pixelSize: 100; text: root.shape }
    TextMetrics { id: wide; font.family: root.font.family; font.variableAxes: root.axes(151); font.pixelSize: 100; text: root.shape }
}
