import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

Rectangle {
    id: st

    property string action: ""
    property string icon: ""
    property string verb: ""
    property string key: ""
    property string shape: "cookie9"
    property color trackColor
    property color fillColor
    property color thumbColor
    property color thumbInk
    property color textColor

    signal picked(string action)

    property real progress: 0
    property bool fired: false
    readonly property Item thumbItem: thumb
    readonly property bool auto: autoAnim.running
    readonly property bool done: st.progress >= 0.92
    readonly property real travel: st.width - 64

    function reset() {
        autoAnim.stop()
        if (st.fired) return
        if (!dragMa.pressed && st.progress > 0) backAnim.restart()
    }

    function clear() {
        autoAnim.stop()
        backAnim.stop()
        st.fired = false
        st.progress = 0
    }

    function slide() {
        if (st.fired) return
        backAnim.stop()
        autoAnim.restart()
    }

    function fire() {
        if (st.fired) return
        st.fired = true
        st.progress = 1
        st.picked(st.action)
    }

    Layout.fillWidth: true
    implicitHeight: 64
    radius: 32
    color: st.trackColor
    clip: true

    Rectangle {
        width: thumb.x + 60
        height: parent.height
        radius: 32
        color: st.fillColor
    }

    Row {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: 20
        spacing: 6
        opacity: 1 - st.progress * 0.35

        CustomText {
            anchors.verticalCenter: parent.verticalCenter
            content: st.done ? "Let go to " + st.verb : "Slide to " + st.verb
            size: 14
            weight: 500
            customColor: st.textColor
        }
        MaterialIconSymbol {
            anchors.verticalCenter: parent.verticalCenter
            content: "keyboard_double_arrow_right"
            iconSize: 18
            customColor: st.textColor
        }
    }

    Item {
        id: thumb
        x: 4 + st.progress * st.travel
        y: 4
        width: 56
        height: 56

        MaterialShapes.ShapeCanvas {
            anchors.fill: parent
            roundedPolygon: st.shape
            color: st.thumbColor
            rotation: st.progress * 160
        }
        MaterialIconSymbol {
            anchors.centerIn: parent
            content: st.icon
            iconSize: 24
            fill: 1
            customColor: st.thumbInk
        }
    }

    MouseArea {
        id: dragMa
        anchors.fill: parent
        hoverEnabled: true
        enabled: !st.fired
        cursorShape: dragMa.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real grab: -1

        onPressed: mouse => {
            autoAnim.stop()
            backAnim.stop()
            dragMa.grab = mouse.x <= thumb.x + 60 ? mouse.x - thumb.x : -1
        }
        onPositionChanged: mouse => {
            if (!dragMa.pressed || dragMa.grab < 0 || st.travel <= 0) return
            st.progress = Math.max(0, Math.min(1, (mouse.x - dragMa.grab - 4) / st.travel))
        }
        onReleased: {
            if (dragMa.grab >= 0 && st.done) st.fire()
            else if (st.progress > 0) backAnim.restart()
            dragMa.grab = -1
        }
        onCanceled: {
            dragMa.grab = -1
            if (st.progress > 0) backAnim.restart()
        }
    }

    SpatialAnim {
        id: backAnim
        target: st
        property: "progress"
        to: 0
    }

    NumberAnimation {
        id: autoAnim
        target: st
        property: "progress"
        to: 1
        duration: 1400
        easing.type: Easing.InOutCubic
        onFinished: if (st.progress >= 0.999) st.fire()
    }
}
