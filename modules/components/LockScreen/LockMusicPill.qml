import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: root

    property real u: 1

    width: row.implicitWidth + 24 * root.u
    height: 64 * root.u
    radius: height / 2
    color: Colors.surfaceContainerHigh
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    Row {
        id: row
        x: 8 * root.u
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14 * root.u

        LockShapeImage {
            anchors.verticalCenter: parent.verticalCenter
            width: 48 * root.u
            height: width
            source: ServiceMusic.activeTrack?.artUrl ?? ""
            trackKey: (ServiceMusic.activeTrack?.title ?? "") + "|" + (ServiceMusic.activeTrack?.artist ?? "")
            shapeName: "circle"
            fallbackIcon: "music_note"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(260 * root.u, Math.max(title.implicitWidth, artist.implicitWidth))

            CustomText {
                id: title
                width: parent.width
                content: ServiceMusic.activeTrack?.title ?? ""
                size: Math.round(18 * root.u)
                weight: 600
            }
            CustomText {
                id: artist
                width: parent.width
                content: ServiceMusic.activeTrack?.artist ?? ""
                size: Math.round(15 * root.u)
                customColor: Colors.surfaceVariantText
            }
        }

        M3IconButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 44 * root.u
            implicitHeight: 44 * root.u
            square: true
            squareRadius: 14 * root.u
            icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
            iconSize: Math.round(24 * root.u)
            iconFill: 1
            iconColor: Colors.primaryText
            color: Colors.primary
            onClicked: ServiceMusic.togglePlaying()
        }
    }
}
