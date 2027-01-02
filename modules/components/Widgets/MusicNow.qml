import QtQuick
import qs.modules.services

QtObject {
    id: root

    property bool preview: false

    readonly property bool hasTrack: root.preview || ServiceMusic.activePlayer !== null
    readonly property string title: root.preview ? "Low Tide Signals"
        : root.hasTrack ? (ServiceMusic.activeTrack?.title ?? "") : "Nothing playing"
    readonly property string artist: root.preview ? "Neon Harbor"
        : root.hasTrack ? (ServiceMusic.activeTrack?.artist ?? "") : "Start something in any player"
    readonly property string album: root.preview ? "Coastal Static"
        : root.hasTrack ? (ServiceMusic.activeTrack?.album ?? "") : ""
    readonly property string albumShown: root.album === "Unknown Album" ? "" : root.album
    readonly property string artUrl: root.preview ? "" : (ServiceMusic.activeTrack?.artUrl ?? "")
    readonly property string source: root.preview ? "Spotify" : (ServiceMusic.activeTrack?.identity ?? "")
    readonly property real length: root.preview ? 222 : ServiceMusic.trackLength
    property real dragTo: -1
    readonly property bool dragging: root.dragTo >= 0
    readonly property real elapsed: root.preview ? 108
        : root.dragging ? root.dragTo * root.length : (ServiceMusic.activePlayer?.position ?? 0)
    readonly property real progress: root.length > 0 ? Math.max(0, Math.min(1, root.elapsed / root.length)) : 0
    readonly property bool playing: root.preview || ServiceMusic.isPlaying
    readonly property bool canSeek: !root.preview && (ServiceMusic.activePlayer?.canSeek ?? false) && root.length > 0
    readonly property bool canToggle: root.preview || ServiceMusic.canTogglePlaying
    readonly property bool canNext: root.preview || ServiceMusic.canGoNext
    readonly property bool canPrevious: root.preview || ServiceMusic.canGoPrevious
    readonly property bool canShuffle: root.preview || ServiceMusic.shuffleSupported
    readonly property string elapsedText: ServiceMusic.formatTime(root.elapsed)
    readonly property string lengthText: root.length > 0 ? ServiceMusic.formatTime(root.length) : "--:--"
    readonly property string remainingText: root.length > 0 ? "−" + ServiceMusic.formatTime(Math.max(0, root.length - root.elapsed)) : ""
    readonly property bool shuffle: root.preview ? false : ServiceMusic.hasShuffle
    readonly property string key: root.title + "|" + root.artist

    function handoff(host, art, shape, title, artist) {
        if (root.preview || !host || ServiceMusic.activePlayer === null)
            return []
        const out = []
        const line = it => it.mapToItem(host, 0, 0, it.width, it.height / Math.max(1, it.lineCount))
        if (art && art.visible && art.width > 0 && root.artUrl !== "")
            out.push({ role: "art", rect: art.mapToItem(host, 0, 0, art.width, art.height), url: root.artUrl, shape: shape })
        if (title && title.visible && title.width > 0 && title.text !== "")
            out.push({ role: "title", rect: line(title), item: title })
        if (artist && artist.visible && artist.width > 0 && artist.text !== "")
            out.push({ role: "artist", rect: line(artist), item: artist })
        return out
    }

    function toggle() {
        if (!root.preview)
            ServiceMusic.togglePlaying()
    }

    function next() {
        if (!root.preview)
            ServiceMusic.next()
    }

    function previous() {
        if (!root.preview)
            ServiceMusic.previous()
    }

    function seek(fraction) {
        if (root.canSeek)
            ServiceMusic.seekTo(fraction)
    }

    function drag(fraction) {
        if (root.canSeek)
            root.dragTo = Math.max(0, Math.min(1, fraction))
    }

    function drop() {
        if (root.dragging)
            root.seek(root.dragTo)
        root.dragTo = -1
    }

    function toggleShuffle() {
        if (!root.preview && ServiceMusic.shuffleSupported)
            ServiceMusic.setShuffle(!ServiceMusic.hasShuffle)
    }
}
