import QtQuick
import QtQuick.Layouts
import qs.modules.utils

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    // Marker so adjacent siblings can detect this as a card
    property bool isCustomCard: true
    onIsCustomCardChanged: Qt.callLater(root._regroup)
    readonly property bool dense: !!root.parent && root.parent.stageDense === true
    readonly property bool nested: !!root.parent && root.parent.stageCardBody === true
    readonly property int outerRadius: root.nested ? 18 : 20
    property real padH: 14
    property real padV: root.dense ? 8 : 14

    property int topRadius: 20
    property int bottomRadius: 20
    // Set to false to skip auto-detection and use explicit topRadius/bottomRadius
    property bool autoRadius: true

    // Children placed directly inside CustomCard go into the inner ColumnLayout
    default property alias content: _layout.data
    property alias contentSpacing: _layout.spacing

    color: Colors.surfaceContainerHigh

    topLeftRadius:     topRadius
    topRightRadius:    topRadius
    bottomLeftRadius:  bottomRadius
    bottomRightRadius: bottomRadius

    Layout.fillWidth: true
    implicitHeight: _layout.implicitHeight + root.padV * 2

    // Check only the immediately adjacent siblings.
    // - If the item directly above is also a CustomCard → flatten the top (radius 5)
    // - If the item directly below is also a CustomCard → flatten the bottom (radius 5)
    // This means cards with ANY non-card element between them stay fully rounded,
    // while truly consecutive CustomCards form a grouped stack automatically.
    Component.onCompleted: { if (autoRadius) Qt.callLater(root.dense ? root._regroup : root._updateRadius) }
    onVisibleChanged: Qt.callLater(root._regroup)

    function _neighbour(dir) {
        if (!parent) return null
        const ch = parent.children
        let i = -1
        for (let k = 0; k < ch.length; k++) {
            if (ch[k] === root) { i = k; break }
        }
        if (i < 0) return null
        for (i += dir; i >= 0 && i < ch.length; i += dir) {
            if (ch[i].visible && !(root.dense && ch[i] instanceof Repeater))
                return ch[i]
        }
        return null
    }

    function _regroup() {
        if (!root.parent) return
        if (root.autoRadius) root._updateRadius()
        for (const dir of [-1, 1]) {
            if (!root.parent) return
            const ch = root.parent.children
            let i = -1
            for (let k = 0; k < ch.length; k++) {
                if (ch[k] === root) { i = k; break }
            }
            for (i += dir; i >= 0 && i < ch.length; i += dir) {
                const n = ch[i]
                if (n.isCustomCard === true && n.autoRadius)
                    n._updateRadius()
                if (n.visible && !(root.dense && n instanceof Repeater))
                    break
            }
        }
    }

    function _updateRadius() {
        if (!parent) return
        const prev = root._neighbour(-1)
        const next = root._neighbour(1)
        root.topRadius    = prev && prev.isCustomCard === true ? 5 : root.outerRadius
        root.bottomRadius = next && next.isCustomCard === true ? 5 : root.outerRadius
    }

    ColumnLayout {
        id: _layout
        anchors.fill: parent
        anchors.leftMargin: root.padH + (root.dense ? 2 : 0)
        anchors.rightMargin: root.padH
        anchors.topMargin: root.padV
        anchors.bottomMargin: root.padV
        spacing: 14
    }
}
