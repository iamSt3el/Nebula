import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

RowLayout {
    id: root

    property string sideShape: "clover4"
    property string playShape: "sunny"
    property string pressShape: "cookie9"
    property real sideSize: 52
    property real playSize: 74
    property real playIconSize: 32
    property color sideTone: Colors.surfaceContainerHigh
    property color sideIconColor: Colors.surfaceText
    property real ringWidth: 0
    property color ringColor: "transparent"
    property bool hero: true

    spacing: 4

    MusicShapeButton {
        id: prevBtn
        HeroTag { key: root.hero ? "prev" : "-"; item: prevBtn; target: true }
        icon: "skip_previous"
        shape: root.sideShape
        side: root.sideSize
        tone: root.sideTone
        iconColor: root.sideIconColor
        usable: ServiceMusic.canGoPrevious
        onTapped: ServiceMusic.previous()
    }

    MusicShapeButton {
        id: playBtn
        HeroTag { key: root.hero ? "play" : "-"; item: playBtn; target: true }
        icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
        shape: root.playShape
        pressShape: root.pressShape
        side: root.playSize
        iconSize: root.playIconSize
        tone: Colors.primary
        iconColor: Colors.primaryText
        ringWidth: root.ringWidth
        ringColor: root.ringColor
        usable: ServiceMusic.canTogglePlaying
        onTapped: ServiceMusic.togglePlaying()
    }

    MusicShapeButton {
        id: nextBtn
        HeroTag { key: root.hero ? "next" : "-"; item: nextBtn; target: true }
        icon: "skip_next"
        shape: root.sideShape
        side: root.sideSize
        tone: root.sideTone
        iconColor: root.sideIconColor
        usable: ServiceMusic.canGoNext
        onTapped: ServiceMusic.next()
    }
}
