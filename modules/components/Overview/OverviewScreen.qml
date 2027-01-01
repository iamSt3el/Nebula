pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

ClippingRectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    required property int wsId
    property rect screenRect: Qt.rect(0, 0, 1920, 1080)
    property real restWidth: 400
    property real ui: 1
    property real wallOpacity: 1
    property url barUrl: ""
    property bool live: false
    property bool hideTiles: false
    property bool selected: false
    property bool dropTarget: false
    property bool moveTarget: false
    property var draggingToplevel: null
    property string search: ""
    property bool tilesInteractive: true

    signal screenClicked()
    signal windowClicked(var toplevel)
    signal windowDragStarted(var toplevel, real wx, real wy)
    signal windowDragMoved(real wx, real wy)
    signal windowDragEnded()

    readonly property var workspace: ServiceWorkspaces.getWorkspace(root.wsId)
    readonly property int windowCount: root.workspace?.toplevels?.values?.length ?? 0

    readonly property real k: Math.min(root.width / Math.max(1, root.screenRect.width), root.height / Math.max(1, root.screenRect.height))
    readonly property real ox: (root.width - root.screenRect.width * root.k) / 2
    readonly property real oy: (root.height - root.screenRect.height * root.k) / 2
    readonly property real restK: root.restWidth / Math.max(1, root.screenRect.width)

    function matches(tl) {
        const q = root.search.trim().toLowerCase()
        if (q === "")
            return true
        return (tl?.title ?? "").toLowerCase().indexOf(q) !== -1 || (tl?.wayland?.appId ?? "").toLowerCase().indexOf(q) !== -1
    }

    property int readyTick: 0
    readonly property bool captured: {
        root.readyTick
        for (let i = 0; i < tiles.count; i++) {
            const t = tiles.itemAt(i)
            if (t && t.placed && !t.ready)
                return false
        }
        return true
    }

    function refresh() {
        for (let i = 0; i < tiles.count; i++) {
            const t = tiles.itemAt(i)
            if (t)
                t.recapture()
        }
    }

    function flyRects(dx, dy) {
        const out = []
        for (let i = 0; i < tiles.count; i++) {
            const t = tiles.itemAt(i)
            if (!t || !t.placed || !t.modelData?.address)
                continue
            const p = t.mapToItem(null, 0, 0)
            out.push({ address: t.modelData.address, rect: [Math.round(dx + p.x), Math.round(dy + p.y), Math.round(t.width), Math.round(t.height)] })
        }
        return out
    }

    color: Qt.alpha(Colors.surface, root.wallOpacity)

    Image {
        anchors.fill: parent
        source: WallpaperTheme.wallpaperScreen
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(640, 360)
        asynchronous: true
        opacity: root.wallOpacity
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.screenClicked()
    }

    Column {
        anchors.centerIn: parent
        spacing: 6
        visible: root.windowCount === 0
        opacity: root.ui * 0.9

        MaterialIconSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            content: "desktop_windows"
            iconSize: Math.max(16, Math.round(root.height * 0.16))
            customColor: Colors.surfaceVariantText
        }

        CustomText {
            anchors.horizontalCenter: parent.horizontalCenter
            content: "Empty"
            size: Math.max(11, Math.round(root.height * 0.07))
            weight: 500
            customColor: Colors.surfaceVariantText
        }
    }

    Repeater {
        id: tiles
        model: root.workspace?.toplevels ?? null

        delegate: Item {
            id: tile

            required property var modelData

            readonly property var geo: tile.modelData?.lastIpcObject ?? null
            readonly property bool placed: !!tile.geo && !!tile.geo.size && tile.geo.size[0] > 0 && tile.geo.size[1] > 0
            readonly property string appId: ServiceApps.toplevelAppId(tile.modelData?.wayland)
            readonly property bool isActive: tile.modelData?.activated ?? false
            readonly property bool dragging: root.draggingToplevel === tile.modelData
            readonly property bool ready: capture.hasContent
            onReadyChanged: root.readyTick++

            readonly property bool glide: root.ui > 0.99
            property real gx: tile.placed ? tile.geo.at[0] : 0
            property real gy: tile.placed ? tile.geo.at[1] : 0
            property real gw: tile.placed ? tile.geo.size[0] : 0
            property real gh: tile.placed ? tile.geo.size[1] : 0
            Behavior on gx { enabled: tile.glide; SpatialAnim {} }
            Behavior on gy { enabled: tile.glide; SpatialAnim {} }
            Behavior on gw { enabled: tile.glide; SpatialAnim {} }
            Behavior on gh { enabled: tile.glide; SpatialAnim {} }

            property real arrive: 1
            EffectsAnim { id: tileArrive; target: tile; property: "arrive"; to: 1 }
            Component.onCompleted: if (root.ui > 0.99) {
                tile.arrive = 0
                tileArrive.start()
            }

            function recapture() {
                if (!capture.live)
                    capture.captureFrame()
            }

            visible: tile.placed
            x: tile.placed ? root.ox + (tile.gx - root.screenRect.x) * root.k : 0
            y: tile.placed ? root.oy + (tile.gy - root.screenRect.y) * root.k : 0
            width: tile.placed ? Math.max(8, tile.gw * root.k) : 0
            height: tile.placed ? Math.max(6, tile.gh * root.k) : 0
            opacity: (root.hideTiles ? 0 : tile.dragging ? 0.35 : root.matches(tile.modelData) ? 1 : 0.3) * tile.arrive

            ClippingRectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                radius: Math.max(2, 14 * root.k)
                color: tile.ready ? Colors.surfaceContainerHigh : Qt.alpha(Colors.surfaceContainerHigh, root.ui)

                ScreencopyView {
                    id: capture
                    anchors.fill: parent
                    captureSource: tile.modelData?.wayland ?? null
                    live: root.live
                    paintCursor: false
                    constraintSize: Qt.size(Math.ceil(tile.placed ? tile.geo.size[0] * root.restK * 1.6 : 64),
                                            Math.ceil(tile.placed ? tile.geo.size[1] * root.restK * 1.6 : 64))
                }

                Image {
                    anchors.centerIn: parent
                    width: Math.min(40, parent.width * 0.4, parent.height * 0.4)
                    height: width
                    visible: !capture.hasContent
                    opacity: root.ui
                    source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(tile.appId)?.icon, "image-missing")
                    sourceSize: Qt.size(48, 48)
                    fillMode: Image.PreserveAspectFit
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Math.max(2, 14 * root.k)
                color: "transparent"
                border.width: 2
                border.color: Colors.primary
                visible: tile.isActive
                opacity: root.ui
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: badge
                anchors.centerIn: parent
                width: Math.min(52, tile.width * 0.34, tile.height * 0.5)
                height: badge.width
                radius: badge.width * 0.26
                color: Qt.alpha(Colors.surface, 0.72)
                visible: capture.hasContent && badge.width >= 14
                opacity: root.ui * (tileArea.containsMouse || root.selected ? 1 : 0.85)

                Image {
                    anchors.centerIn: parent
                    width: parent.width * 0.72
                    height: width
                    source: IconUtil.themeIcon(DesktopEntries.heuristicLookup(tile.appId)?.icon, "image-missing")
                    sourceSize: Qt.size(48, 48)
                    fillMode: Image.PreserveAspectFit
                }
            }

            MouseArea {
                id: tileArea

                property point pressPos: Qt.point(0, 0)
                property bool armed: false

                anchors.fill: parent
                enabled: root.tilesInteractive && root.ui > 0.99
                hoverEnabled: true
                preventStealing: true
                cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                onPressed: e => {
                    tileArea.pressPos = Qt.point(e.x, e.y)
                    tileArea.armed = true
                }
                onPositionChanged: e => {
                    if (!tileArea.armed)
                        return
                    const p = tile.mapToItem(null, e.x, e.y)
                    if (!tile.dragging) {
                        const dx = e.x - tileArea.pressPos.x
                        const dy = e.y - tileArea.pressPos.y
                        if (dx * dx + dy * dy < 36)
                            return
                        root.windowDragStarted(tile.modelData, p.x, p.y)
                    } else {
                        root.windowDragMoved(p.x, p.y)
                    }
                }
                onReleased: {
                    tileArea.armed = false
                    if (tile.dragging)
                        root.windowDragEnded()
                    else
                        root.windowClicked(tile.modelData)
                }
                onCanceled: {
                    tileArea.armed = false
                    if (tile.dragging)
                        root.windowDragEnded()
                }
            }
        }
    }

    Image {
        x: root.ox
        y: root.oy
        width: root.screenRect.width * root.k
        height: root.screenRect.height * root.k
        visible: root.barUrl.toString() !== "" && opacity > 0.001
        opacity: root.wallOpacity
        source: root.barUrl
        cache: false
        smooth: true
        mipmap: true
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 3
        border.color: root.dropTarget ? Colors.tertiary : root.moveTarget ? Qt.alpha(Colors.tertiary, 0.6) : Colors.primary
        opacity: (root.selected || root.dropTarget || root.moveTarget ? 1 : 0) * root.ui
        Behavior on opacity { EffectsAnim { speed: "fast" } }
        Behavior on border.color { EffectsColorAnim { speed: "fast" } }
    }
}
