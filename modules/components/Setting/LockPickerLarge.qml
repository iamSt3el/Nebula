import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.LockScreen as L

FocusScope {
    id: large

    property Item from: null
    property string style: ""
    property bool greeter: false
    property real t: 0
    property rect start: Qt.rect(0, 0, 100, 56)
    property bool leaving: false
    readonly property real wide: Math.min(large.width - 24, (large.height - 24) * 16 / 9)
    readonly property real tall: large.wide * 0.5625

    signal closed()

    function measure() {
        const at = large.from.mapToItem(large, 0, 0)
        large.start = Qt.rect(at.x, at.y, large.from.width, large.from.height)
    }

    function begin() {
        if (!large.from || large.leaving)
            return
        large.measure()
        large.from.opacity = 0
        move.to = 1
        move.duration = M3Motion.scaled(560)
        move.restart()
    }

    function leave() {
        if (large.leaving)
            return
        large.leaving = true
        large.measure()
        move.stop()
        move.to = 0
        move.duration = M3Motion.scaled(440)
        move.restart()
    }

    function mix(a, b) {
        return Math.round(a + (b - a) * large.t)
    }

    anchors.fill: parent
    z: 300
    focus: true
    Keys.onEscapePressed: large.leave()
    Component.onCompleted: large.forceActiveFocus()
    Component.onDestruction: if (large.from) large.from.opacity = 1

    NumberAnimation {
        id: move
        target: large
        property: "t"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
        onFinished: {
            if (!large.leaving)
                return
            large.from.opacity = 1
            large.closed()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 20
        color: Colors.surfaceContainerLowest
        opacity: 0.94 * large.t
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: large.leave()
        onWheel: wheel => wheel.accepted = true
    }

    ClippingRectangle {
        x: large.mix(large.start.x, (large.width - large.wide) / 2)
        y: large.mix(large.start.y, (large.height - large.tall) / 2)
        width: large.mix(large.start.width, large.wide)
        height: large.mix(large.start.height, large.tall)
        radius: 20 + 4 * large.t
        color: "black"
        visible: move.running || large.t > 0
        enabled: false

        Image {
            anchors.fill: parent
            source: WallpaperTheme.wallpaperScreen
            sourceSize.width: 1920
            sourceSize.height: 1080
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        Loader {
            width: Math.max(parent.width, parent.height * 16 / 9)
            height: width * 0.5625
            asynchronous: true
            onLoaded: large.begin()
            sourceComponent: L.LockPreview {
                live: true
                layoutStyle: large.style
                greeter: large.greeter
            }
        }
    }

    M3Button {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(18, (large.height - large.tall) / 2 + 18)
        visible: opacity > 0.01
        opacity: Math.max(0, large.t * 3 - 2)
        variant: "tonal"
        icon: "close"
        label: "Close"
        onClicked: large.leave()
    }
}
