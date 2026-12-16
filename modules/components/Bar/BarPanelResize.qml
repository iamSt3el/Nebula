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

Item {
    id: sizeChrome

    required property Item block
    property bool resizing: false
    property string resizeKind: ""

    function beginResize() {
        const k = sizeChrome.block.sizeKind
        sizeChrome.resizing = true
        sizeChrome.resizeKind = k
        BarLayout.setDraft(k, BarLayout.panelW(k), Math.round(sizeChrome.block.contentHeight(k)))
    }

    function updateResize(w, h) {
        const k = sizeChrome.resizeKind
        const d = BarLayout.draftOf(k)
        if (!d)
            return
        BarLayout.setDraft(k, w === undefined ? d.w : BarLayout.clampPanelW(k, w),
                           h === undefined ? d.h : Math.min(sizeChrome.block.heightCap(k), BarLayout.clampPanelH(k, Math.max(0, h))))
    }

    function endResize() {
        const k = sizeChrome.resizeKind
        const d = BarLayout.draftOf(k)
        sizeChrome.resizing = false
        if (d)
            BarLayout.setPanelSize(k, d.w, d.h)
    }

    z: 45
    visible: sizeChrome.block.sizeHandles
    opacity: sizeChrome.block.sizeHandles ? 1 : 0
    x: sizeChrome.block.tabX
    y: sizeChrome.block.tabContentTop
    width: sizeChrome.block.tabW
    height: sizeChrome.block.tabContentH

    BarResizeHandle {
        block: sizeChrome.block
        resizer: sizeChrome
        side: "left"
        visible: !sizeChrome.block.flushL
        x: 0
        anchors.verticalCenter: parent.verticalCenter
    }
    BarResizeHandle {
        block: sizeChrome.block
        resizer: sizeChrome
        side: "right"
        visible: !sizeChrome.block.flushR
        x: parent.width - width
        anchors.verticalCenter: parent.verticalCenter
    }
    BarResizeHandle {
        block: sizeChrome.block
        resizer: sizeChrome
        side: sizeChrome.block.far ? "top" : "bottom"
        anchors.horizontalCenter: parent.horizontalCenter
        y: sizeChrome.block.far ? 0 : parent.height - height
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: sizeBubble
        visible: sizeChrome.resizing
        anchors.centerIn: parent
        width: sizeLabel.implicitWidth + 24
        height: 32
        radius: 16
        color: Colors.inverseSurface
        transform: sizeChrome.block.vertical ? [sizeFlip] : []

        Matrix4x4 { id: sizeFlip; matrix: sizeChrome.block.flipAbout(sizeBubble.width, sizeBubble.height) }

        CustomText {
            id: sizeLabel
            anchors.centerIn: parent
            readonly property var draft: BarLayout.draftOf(sizeChrome.resizeKind)
            content: draft ? draft.w + " × " + Math.round(draft.h) : ""
            size: 13
            weight: 700
            customColor: Colors.inverseSurfaceText
            font.features: { "tnum": 1 }
        }
    }
}
