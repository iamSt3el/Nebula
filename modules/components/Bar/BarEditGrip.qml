import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Edit

Rectangle {
    id: grip
    required property Item host
    property string tip: ""
    property var starter: null
    readonly property alias area: gripMouse
    implicitWidth: 30
    implicitHeight: 40
    radius: 15
    color: gripMouse.containsMouse || gripMouse.pressed ? Qt.alpha(Colors.primary, 0.14) : "transparent"
    Behavior on color { EffectsColorAnim { speed: "fast" } }

    MaterialIconSymbol {
        anchors.centerIn: parent
        content: "drag_indicator"
        iconSize: 18
        customColor: Colors.surfaceVariantText
    }

    MouseArea {
        id: gripMouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: grip.host.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point pressAt: Qt.point(0, 0)
        property bool live: false
        onPressed: mouse => {
            gripMouse.pressAt = gripMouse.mapToItem(null, mouse.x, mouse.y)
            gripMouse.live = false
        }
        onPositionChanged: mouse => {
            const e = grip.host.editor
            if (!gripMouse.pressed || !e)
                return
            const p = gripMouse.mapToItem(null, mouse.x, mouse.y)
            if (!gripMouse.live) {
                if (Math.hypot(p.x - gripMouse.pressAt.x, p.y - gripMouse.pressAt.y) <= 4)
                    return
                gripMouse.live = grip.starter ? grip.starter() === true : false
                if (!gripMouse.live)
                    return
            }
            e.update(p.x, p.y)
        }
        onReleased: {
            if (gripMouse.live && grip.host.editor && grip.host.editor.mode !== "")
                grip.host.editor.finish()
            gripMouse.live = false
        }
        onCanceled: {
            if (gripMouse.live && grip.host.editor && grip.host.editor.mode !== "")
                grip.host.editor.cancel()
            gripMouse.live = false
        }
    }

    CustomToolTip { content: grip.tip; visible: gripMouse.containsMouse && !gripMouse.pressed }
}
