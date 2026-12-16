import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import Qt5Compat.GraphicalEffects as GE
import QtQuick.Shapes
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

MouseArea {
    id: handle

    required property Item block
    required property Item resizer

    property string side: "left"
    readonly property bool vertical: handle.side === "left" || handle.side === "right"
    property real startW: 0
    property real anchorX: 0
    property bool centred: true

    z: 60
    width: handle.vertical ? 16 : 72
    height: handle.vertical ? 72 : 16
    hoverEnabled: true
    preventStealing: true
    cursorShape: handle.vertical !== handle.block.vertical ? Qt.SizeHorCursor : Qt.SizeVerCursor

    onPressed: mouse => {
        handle.resizer.beginResize()
        handle.centred = !handle.block.flushL && !handle.block.flushR
        handle.anchorX = handle.centred ? handle.block.tabX + handle.block.tabW / 2
            : handle.block.flushR ? handle.block.tabX + handle.block.tabW : handle.block.tabX
    }
    onPositionChanged: mouse => {
        if (!handle.pressed)
            return
        const p = handle.mapToItem(handle.block, mouse.x, mouse.y)
        if (handle.vertical) {
            const d = Math.abs(p.x - handle.anchorX)
            const along = handle.centred ? d * 2 : d
            if (handle.block.vertical)
                handle.resizer.updateResize(undefined, along)
            else
                handle.resizer.updateResize(along, undefined)
        } else {
            const across = handle.block.far ? -p.y : p.y - handle.block.barH
            if (handle.block.vertical)
                handle.resizer.updateResize(across, undefined)
            else
                handle.resizer.updateResize(undefined, across)
        }
    }
    onReleased: handle.resizer.endResize()
    onCanceled: handle.resizer.endResize()

    Rectangle {
        anchors.centerIn: parent
        width: handle.vertical ? 5 : (handle.containsMouse || handle.pressed ? 56 : 44)
        height: handle.vertical ? (handle.containsMouse || handle.pressed ? 56 : 44) : 5
        radius: 2.5
        color: handle.pressed ? Colors.primary : handle.containsMouse ? Qt.alpha(Colors.primary, 0.85)
                                                                      : Qt.alpha(Colors.outline, 0.9)
        Behavior on width { SpatialAnim { speed: "fast" } }
        Behavior on height { SpatialAnim { speed: "fast" } }
        Behavior on color { EffectsColorAnim {} }
    }
}
