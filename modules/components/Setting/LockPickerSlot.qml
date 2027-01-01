import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.components.LockScreen as L

ClippingRectangle {
    id: slot

    property string style: ""
    property bool greeter: false
    property bool live: false
    property bool on: false
    property real boxWidth: 100
    property real boxHeight: 100
    property real fullWidth: 100
    property string kind: "fade"
    property real fromX: 0
    property real fromWidth: 40
    property int dir: 1
    property real t: 1
    property real away: 0
    property int awayDir: 0

    readonly property bool loaded: stage.status === Loader.Ready
    readonly property real aim: L.LockCatalog.entry(slot.style).aim ?? 0.5
    readonly property real k: 1 - slot.t
    readonly property int edgeL: Math.round(slot.kind === "rise" ? slot.fromX * slot.k
        : slot.kind === "pour" && slot.dir > 0 ? slot.boxWidth * slot.k : 0)
    readonly property int edgeR: Math.round(slot.kind === "rise" ? slot.boxWidth - (slot.boxWidth - slot.fromX - slot.fromWidth) * slot.k
        : slot.kind === "pour" && slot.dir < 0 ? slot.boxWidth * slot.t : slot.boxWidth)
    readonly property int edgeT: slot.kind === "rise" ? Math.round((slot.boxHeight - 28) * slot.k) : 0

    x: slot.edgeL
    y: slot.edgeT
    width: Math.max(1, slot.edgeR - slot.edgeL)
    height: Math.max(1, slot.boxHeight - slot.edgeT)
    color: "black"
    visible: slot.on
    enabled: false
    opacity: Math.max(0.01, slot.kind === "fade" ? slot.t : slot.t > 0 ? 1 : 0)

    Item {
        readonly property real slide: slot.kind === "pour" ? 60 * slot.dir * slot.k : 0

        width: Math.max(slot.fullWidth, slot.boxWidth)
        height: Math.round(width * 0.5625)
        x: Math.round(slide - slot.edgeL - (width - slot.boxWidth) * slot.aim - 40 * slot.awayDir * slot.away)
        y: Math.round(-slot.edgeT - (height - slot.boxHeight) / 2)

        Image {
            anchors.fill: parent
            source: WallpaperTheme.wallpaperScreen
            sourceSize.width: 1920
            sourceSize.height: 1080
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        Loader {
            id: stage
            width: Math.max(parent.width, parent.height * 16 / 9)
            height: width * 0.5625
            asynchronous: true
            active: slot.on && slot.style !== ""
            sourceComponent: L.LockPreview {
                live: slot.live
                layoutStyle: slot.style
                greeter: slot.greeter
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.5 * slot.away
    }
}
