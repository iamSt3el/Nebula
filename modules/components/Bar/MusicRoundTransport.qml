import QtQuick
import QtQuick.Layouts
import qs.modules.services
import qs.modules.customComponents

RowLayout {
    id: root

    property real sideSize: 44
    property real playSize: 60
    property real playRadius: 20
    property bool hero: true

    spacing: 8

    MusicRoundButton {
        id: prevBtn
        HeroTag { key: root.hero ? "prev" : "-"; item: prevBtn; target: true }
        icon: "skip_previous"
        side: root.sideSize
        usable: ServiceMusic.canGoPrevious
        onTapped: ServiceMusic.previous()
    }

    MusicRoundButton {
        id: playBtn
        HeroTag { key: root.hero ? "play" : "-"; item: playBtn; target: true }
        icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
        side: root.playSize
        filled: true
        cornerRadius: ServiceMusic.isPlaying ? root.playRadius : root.playSize / 2
        usable: ServiceMusic.canTogglePlaying
        onTapped: ServiceMusic.togglePlaying()
    }

    MusicRoundButton {
        id: nextBtn
        HeroTag { key: root.hero ? "next" : "-"; item: nextBtn; target: true }
        icon: "skip_next"
        side: root.sideSize
        usable: ServiceMusic.canGoNext
        onTapped: ServiceMusic.next()
    }
}
