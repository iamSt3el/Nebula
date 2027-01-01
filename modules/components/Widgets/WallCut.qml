import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services

Item {
    id: root

    property string screenName: ""
    property bool editing: false
    property bool near: false
    property bool used: false

    readonly property var wall: GlobalStates.wallWindows[root.screenName] ?? null
    readonly property var scene: ServiceWallDepth.scene
    readonly property string file: root.used || root.editing ? (root.scene?.mask ?? "") : ""
    readonly property bool ready: root.wall !== null && root.file !== "" && mask.status === Image.Ready
        && root.wall.frontSource === root.scene.source && !root.wall.moving && ServiceArrival.idle
    readonly property bool flows: root.wall !== null && ServiceWallDepth.on && !root.editing && ServiceArrival.idle
    readonly property vector4d rest: root.editing ? root.flat : root.wall ? root.wall.restView : Qt.vector4d(0, 0, 1, 1)
    readonly property vector4d flat: {
        const a = mask.implicitWidth / Math.max(1, mask.implicitHeight)
        const b = root.width / Math.max(1, root.height)
        if (!(a > 0))
            return Qt.vector4d(0, 0, 1, 1)
        return a > b ? Qt.vector4d((1 - b / a) / 2, 0, b / a, 1) : Qt.vector4d(0, (1 - a / b) / 2, 1, a / b)
    }

    onNearChanged: root.used = root.used || root.near
    onSceneChanged: root.used = root.near

    readonly property Item mask: mask
    readonly property Item map: map.status === Image.Ready ? map : mask
    readonly property Item picture: picture
    readonly property real mapped: root.wall && map.status === Image.Ready && root.wall.depthMatch ? root.wall.depthMix : 0

    Image {
        id: mask
        visible: false
        source: root.file
        asynchronous: true
        cache: true
    }

    Image {
        id: map
        visible: false
        source: root.file !== "" && root.wall ? root.wall.depthPath : ""
        asynchronous: true
        cache: false
    }

    Image {
        id: picture
        visible: false
        source: root.editing && root.file !== "" ? root.scene.source : ""
        sourceSize.width: 1600
        asynchronous: true
    }
}
