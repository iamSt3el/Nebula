import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import Nebula
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property Item tone: null
    property real progress: 0
    property real maxWidth: 440

    readonly property var view: {
        const s = ServiceWallpaper
        if (s.finishedItem) return { mood: "done", item: s.finishedItem }
        if (s.downloadingItem) return { mood: s.downloadState || "connecting", item: s.downloadingItem }
        if (s.failedItem) return { mood: "failed", item: s.failedItem }
        return null
    }
    readonly property string fresh: {
        const s = ServiceWallpaper
        if (s.finishedItem) return s.finishedApplied ? "Set as your wallpaper" : "Saved to your folder"
        if (!s.downloadingItem) return s.failedItem ? root.nameOf(s.failedItem) : ""
        if (s.downloadState === "connecting") return "Connecting…"
        if (s.downloadState === "retrying") return "Reconnecting…"
        if (s.downloadState === "") return ""
        if (s.downloadTotalBytes <= 0) return "Downloading…"
        return root.amount(s.downloadedBytes, s.downloadTotalBytes) + root.timeLeft(s.downloadLeft)
    }

    readonly property bool open: root.view !== null
    property var shown: ({ mood: "connecting", item: null })
    property string line: ""
    property var next: null
    property real held: 0

    readonly property string mood: root.shown.mood
    readonly property bool done: root.mood === "done"
    readonly property bool failed: root.mood === "failed"
    readonly property bool counting: root.mood === "downloading" || root.mood === "retrying"
    readonly property int waiting: ServiceWallpaper.queuedItems.length

    property real reveal: root.open ? 1 : 0
    property real full: root.waiting > 0 && !root.failed ? 440 : 390
    readonly property real inside: Math.max(0, Math.min(1, root.reveal * 2 - 1))

    function nameOf(item) {
        return item ? "wallhaven-" + item.id : ""
    }

    function amount(got, all) {
        return (got / 1048576).toFixed(1) + " of " + (all / 1048576).toFixed(1) + " MB"
    }

    function timeLeft(s) {
        if (s < 0) return ""
        return "  ·  " + (s < 60 ? Math.max(1, s) + " s left" : Math.ceil(s / 60) + " min left")
    }

    function takeView() {
        if (root.view) root.shown = root.view
    }

    function takeNext() {
        if (root.waiting > 0) root.next = ServiceWallpaper.queuedItems[0]
    }

    onViewChanged: root.takeView()
    onFreshChanged: if (root.fresh !== "") root.line = root.fresh
    onMoodChanged: if (root.mood === "connecting") root.held = 0
    onProgressChanged: if (root.progress > 0) root.held = root.progress
    Component.onCompleted: {
        root.takeView()
        root.takeNext()
        root.line = root.fresh
        root.held = root.progress
    }

    Connections {
        target: ServiceWallpaper
        function onQueuedItemsChanged() { root.takeNext() }
    }

    width: Math.max(64, 64 + (Math.min(root.maxWidth, root.full) - 64) * root.reveal)
    height: 64
    opacity: root.open ? 1 : 0
    visible: opacity > 0

    Behavior on reveal { SpatialAnim {} }
    Behavior on full { SpatialAnim {} }
    Behavior on opacity { EffectsAnim {} }

    HoverHandler { id: hover }

    Timer {
        interval: 8000
        running: root.open && root.failed && !hover.hovered
        onTriggered: ServiceWallpaper.failedItem = null
    }

    RectangularShadow {
        anchors.fill: body
        radius: body.radius
        blur: 28
        spread: 0
        offset.y: 8
        color: Qt.alpha(Colors.shadow, 0.45)
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: 32
        color: root.failed ? Colors.errorContainer : root.tone.containerHighest
        Behavior on color { EffectsColorAnim {} }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
    }

    Item {
        id: dial
        x: 5
        anchors.verticalCenter: parent.verticalCenter
        width: 54
        height: 54

        ClippingRectangle {
            anchors.centerIn: parent
            width: root.failed ? 40 : 34
            height: width
            radius: width / 2
            color: root.tone.container
            Behavior on width { SpatialAnim { speed: "fast" } }
            SwapImage {
                anchors.fill: parent
                source: ServiceWallpaper.onlineThumbUrl(root.shown.item)
                decode: 96
            }
        }

        CustomCircularLoader {
            anchors.centerIn: parent
            size: 54
            waveAmplitude: 1.6
            wavelength: 14
            trackGap: 9
            flat: root.mood === "retrying"
            value: root.mood === "connecting" ? -1 : root.held
            highlightColor: root.mood === "retrying" ? root.tone.outline : root.tone.primary
            trackColor: Qt.alpha(root.tone.text, 0.24)
            opacity: root.done || root.failed ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { EffectsAnim { speed: "fast" } }
        }

        ShapePainter {
            id: badge
            property real pop: root.done ? 1 : 0
            anchors.centerIn: parent
            width: 25 + 25 * badge.pop
            height: width
            fromShape: "circle"
            toShape: "cookie9"
            progress: Math.min(1, badge.pop)
            color: root.tone.primary
            opacity: root.done ? 1 : 0
            visible: opacity > 0
            Behavior on pop { SpatialAnim {} }
            Behavior on opacity { EffectsAnim { speed: "fast" } }
            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "check"
                iconSize: 12 + 13 * badge.pop
                customColor: root.tone.primaryText
            }
        }
    }

    Column {
        anchors.left: dial.right
        anchors.leftMargin: 11
        anchors.right: root.failed ? retry.left : tail.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        opacity: root.inside
        CustomText {
            width: parent.width
            content: root.failed ? "Couldn't download" : root.nameOf(root.shown.item)
            size: 13
            weight: 700
            customColor: root.failed ? Colors.errorContainerText : root.tone.text
        }
        CustomText {
            width: parent.width
            content: root.line
            size: 12
            weight: 400
            customColor: root.failed ? Colors.errorContainerText : root.tone.subtext
        }
    }

    Row {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        opacity: root.failed ? 0 : root.inside
        visible: opacity > 0

        CustomText {
            id: percent
            width: Math.ceil(widest.advanceWidth)
            height: 40
            horizontalAlignment: Text.AlignRight
            content: Math.round(root.held * 100) + "%"
            size: 20
            weight: 700
            font.features: ({ "tnum": 1 })
            customColor: root.tone.text
            opacity: root.counting ? 1 : 0
            Behavior on opacity { EffectsAnim { speed: "fast" } }
            TextMetrics {
                id: widest
                font: percent.font
                text: "100%"
            }
        }

        Item {
            width: root.waiting > 0 ? 50 : 0
            height: 40
            opacity: root.waiting > 0 ? 1 : 0
            visible: opacity > 0
            Behavior on width { SpatialAnim {} }
            Behavior on opacity { EffectsAnim {} }

            ClippingRectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 38
                height: 38
                radius: 13
                color: root.tone.container
                SwapImage {
                    anchors.fill: parent
                    source: ServiceWallpaper.onlineThumbUrl(root.next)
                    decode: 96
                }
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.55)
                    opacity: dropArea.containsMouse ? 1 : 0
                    Behavior on opacity { EffectsAnim { speed: "fast" } }
                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "close"
                        iconSize: 18
                        customColor: "white"
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: -5
                y: -4
                width: Math.max(18, count.implicitWidth + 8)
                height: 18
                radius: 9
                color: root.tone.primary
                CustomText {
                    id: count
                    anchors.centerIn: parent
                    content: String(Math.max(1, root.waiting))
                    size: 11
                    weight: 700
                    customColor: root.tone.primaryText
                }
            }

            MouseArea {
                id: dropArea
                anchors.right: parent.right
                width: 38
                height: parent.height
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.next) ServiceWallpaper.unqueueDownload(root.next.id)
            }
        }

        Item {
            width: 52
            height: 40
            opacity: root.done ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { EffectsAnim { speed: "fast" } }
            M3IconButton {
                anchors.right: parent.right
                icon: "close"
                iconSize: 18
                color: root.tone.outlineVariant
                iconColor: root.tone.text
                iconHoverColor: root.tone.text
                enabledButton: !root.done
                tip: "Cancel this download"
                onClicked: ServiceWallpaper.cancelDownload()
            }
        }
    }

    Rectangle {
        id: retry
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: retryText.implicitWidth + 32
        height: 40
        radius: retryArea.pressed ? 12 : 20
        color: Colors.errorContainerText
        opacity: root.failed ? root.inside : 0
        visible: opacity > 0
        Behavior on radius { SpatialAnim { speed: "fast" } }
        CustomText {
            id: retryText
            anchors.centerIn: parent
            content: "Try again"
            size: 13
            weight: 700
            customColor: Colors.errorContainer
        }
        CustomMouseArea {
            id: retryArea
            radius: retry.radius
            hoverEnabled: true
            onClicked: ServiceWallpaper.retryDownload(root.shown.item)
        }
    }
}
