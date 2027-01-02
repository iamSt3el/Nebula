import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: pic

    property string entry: ""
    property real openT: 0
    property real closedH: 84
    property real maxOpenH: 320

    readonly property var dims: ServiceCliphist.getImageDimensions(pic.entry)
    readonly property string path: ServiceCliphist.getImagePath(pic.entry)
    readonly property bool ready: img.status === Image.Ready
    readonly property rect painted: Qt.rect(img.x, img.y, img.width, img.height)
    readonly property real iw: Math.max(1, pic.dims.width)
    readonly property real ih: Math.max(1, pic.dims.height)
    readonly property real openH: Math.max(pic.closedH, Math.min(pic.maxOpenH, pic.ih * Math.min(1, pic.width / pic.iw)))
    readonly property real cover: Math.min(1, Math.max(pic.width / pic.iw, pic.closedH / pic.ih))
    readonly property real contain: Math.min(1, pic.width / pic.iw, pic.openH / pic.ih)
    readonly property real zoom: pic.cover + (pic.contain - pic.cover) * pic.openT

    clip: true

    Image {
        id: img
        anchors.centerIn: parent
        width: pic.iw * pic.zoom
        height: pic.ih * pic.zoom
        asynchronous: true
        cache: false
        smooth: true
        mipmap: true
        sourceSize.width: Math.min(pic.iw, Math.ceil(pic.iw * Math.max(pic.cover, pic.contain) * Screen.devicePixelRatio))
        opacity: pic.ready ? 1 : 0
        Behavior on opacity { EffectsAnim { speed: "fast" } }
    }

    Process {
        running: pic.path !== ""
        command: ["bash", "-c",
            'mkdir -p "$1" && { [ -s "$2" ] || { printf "%s" "$3" | cliphist decode > "$2.$$" && mv -f "$2.$$" "$2"; }; }',
            "_", ServiceCliphist.cliphistDecodeDir, pic.path, pic.entry]
        onExited: exitCode => {
            if (exitCode === 0)
                img.source = pic.path
        }
    }
}
