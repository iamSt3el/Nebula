import QtQuick
import QtQuick.Effects
import qs.modules.settings

Item {
    id: root

    property string source: ""
    property int decode: 256
    property int fillMode: Image.PreserveAspectCrop
    property bool mipmap: false
    property real blurMax: 20
    property int duration: M3Motion.scaled(420)

    property int front: 0
    property string urlA: ""
    property string urlB: ""
    property real mix: 1
    property bool pending: false
    property bool started: false

    readonly property bool swapping: fade.running
    readonly property bool ready: (root.front === 0 ? imgA : imgB).status === Image.Ready
    readonly property string frontUrl: root.front === 0 ? root.urlA : root.urlB
    readonly property real outMix: Math.min(1, root.mix / 0.75)
    readonly property bool blurOn: root.swapping && fx.status === Loader.Ready

    property bool placed: false
    readonly property bool inWindow: root.Window.window !== null
    onInWindowChanged: if (root.inWindow) root.placed = true

    Component.onCompleted: {
        if (root.inWindow)
            root.placed = true
        root.urlA = root.source
        root.front = 0
        root.started = true
    }

    onSourceChanged: root.take()

    function take() {
        if (!root.started)
            return
        if (fade.running) {
            fade.stop()
            root.settle()
        }
        if (root.source === root.frontUrl) {
            root.pending = false
            if (root.front === 0)
                root.urlB = ""
            else
                root.urlA = ""
            return
        }
        if (M3Motion.speed <= 0 || !root.inWindow) {
            root.pending = false
            if (root.front === 0) {
                root.urlA = root.source
                root.urlB = ""
            } else {
                root.urlB = root.source
                root.urlA = ""
            }
            return
        }
        if (root.front === 0)
            root.urlB = root.source
        else
            root.urlA = root.source
        root.pending = true
        root.check()
    }

    function check() {
        if (!root.pending)
            return
        const back = root.front === 0 ? imgB : imgA
        if (root.source === "" || back.status === Image.Ready || back.status === Image.Error)
            root.start()
    }

    function start() {
        root.pending = false
        root.mix = 0
        fade.restart()
    }

    function settle() {
        if (root.front === 0)
            root.urlA = ""
        else
            root.urlB = ""
        root.front = 1 - root.front
        root.mix = 1
    }

    NumberAnimation {
        id: fade
        target: root
        property: "mix"
        from: 0
        to: 1
        duration: Math.max(1, root.duration)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
        onFinished: root.settle()
    }

    function alphaFor(index) {
        if (!root.swapping)
            return index === root.front ? 1 : 0
        return index === root.front ? 1 - root.outMix : root.mix
    }

    function blurFor(index) {
        return index === root.front ? root.outMix : 1 - root.mix
    }

    Image {
        id: imgA
        anchors.fill: parent
        source: root.urlA
        sourceSize.width: root.decode
        sourceSize.height: root.decode
        fillMode: root.fillMode
        mipmap: root.mipmap
        asynchronous: true
        visible: !root.blurOn && opacity > 0.001
        opacity: root.alphaFor(0)
        onStatusChanged: if (root.front === 1) root.check()
    }

    Image {
        id: imgB
        anchors.fill: parent
        source: root.urlB
        sourceSize.width: root.decode
        sourceSize.height: root.decode
        fillMode: root.fillMode
        mipmap: root.mipmap
        asynchronous: true
        visible: !root.blurOn && opacity > 0.001
        opacity: root.alphaFor(1)
        onStatusChanged: if (root.front === 0) root.check()
    }

    Loader {
        id: fx
        anchors.fill: parent
        active: root.placed
        sourceComponent: Item {
            MultiEffect {
                anchors.fill: parent
                source: imgA
                visible: root.blurOn && opacity > 0.001
                opacity: root.alphaFor(0)
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: Math.round(root.blurMax)
                blur: root.blurFor(0)
            }

            MultiEffect {
                anchors.fill: parent
                source: imgB
                visible: root.blurOn && opacity > 0.001
                opacity: root.alphaFor(1)
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: Math.round(root.blurMax)
                blur: root.blurFor(1)
            }
        }
    }
}
