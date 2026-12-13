import Quickshell
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

M3ContextMenu {
    id: root

    property var target: null
    property bool online: false
    property bool deleteConfirm: false
    readonly property string targetLocal: root.online && root.target ? ServiceWallpaper.localFor(root.target) : ""
    readonly property bool busy: root.online && !!root.target && ServiceWallpaper.downloadingId === root.target.id
    readonly property bool queued: root.online && !!root.target && ServiceWallpaper.queuedIds.indexOf(root.target.id) >= 0
    readonly property bool faved: !root.online && !!root.target && ServiceWallpaper.isFavorite(root.target)
    readonly property string originalPath: !root.online && root.target ? ServiceWallpaper.getOriginalPath(root.target) : ""

    signal applyRequested(var item)

    function show(x, y, data, isOnline) {
        root.deleteConfirm = false
        root.online = isOnline
        root.target = data
        root.open(x, y)
    }

    onClosed: root.deleteConfirm = false

    menuWidth: 230
    title: !root.target ? "" : root.online ? (root.target.id ?? "") : root.originalPath.split("/").pop()
    subtitle: !root.target ? ""
        : root.online ? (root.target.resolution ?? "") + " · " + ((root.target.fileSize ?? 0) / 1048576).toFixed(1) + " MB"
        : root.deleteConfirm ? "Delete this file permanently?"
        : root.originalPath
    subtitleElide: root.online || root.deleteConfirm ? Text.ElideRight : Text.ElideLeft
    thumbSource: !root.target ? "" : root.online ? (root.target.thumbUrl ?? "") : "file://" + root.target

    readonly property var localActions: [
        { icon: "wallpaper", tone: "primary", label: "Set as Wallpaper",
          run: () => root.applyRequested(root.target) },
        { icon: "favorite", fill: root.faved ? 1 : 0, tint: root.faved ? Colors.error : Colors.outline,
          label: root.faved ? "Remove from Favorites" : "Add to Favorites",
          run: () => ServiceWallpaper.toggleFavorite(root.target) },
        { icon: "content_copy", label: "Copy Path",
          run: () => { Quickshell.clipboardText = root.originalPath } }
    ]

    readonly property var deleteActions: root.deleteConfirm
        ? [
            { icon: "delete_forever", tone: "error", label: "Yes, delete permanently",
              run: () => ServiceWallpaper.deleteWallpaper(root.target) },
            { icon: "close", label: "Cancel", keepOpen: true,
              run: () => { root.deleteConfirm = false } }
        ]
        : [
            { icon: "delete", tone: "error", label: "Delete File", keepOpen: true,
              run: () => { root.deleteConfirm = true } }
        ]

    readonly property var onlineActions: [
        { icon: root.busy ? "hourglass_empty" : root.queued ? "schedule" : root.targetLocal !== "" ? "wallpaper" : "download",
          tone: "primary",
          label: root.busy ? "Downloading…" : root.queued ? "Queued" : root.targetLocal !== "" ? "Set as Wallpaper" : "Download & Set",
          badge: root.busy ? Math.round(ServiceWallpaper.downloadProgress * 100) + "%" : "",
          run: () => { if (!root.busy) root.applyRequested(root.target) } },
        { icon: "download", label: "Download Only",
          visible: root.targetLocal === "" && !root.busy && !root.queued,
          run: () => ServiceWallpaper.saveWallpaper(root.target) },
        { icon: "content_copy", label: "Copy Image URL",
          run: () => { Quickshell.clipboardText = root.target?.fullUrl ?? "" } },
        { icon: "open_in_new", label: "Open in Browser",
          run: () => ServiceWallpaper.openOnWallhaven(root.target) }
    ]

    actions: root.online ? root.onlineActions : root.localActions.concat(root.deleteActions)
}
