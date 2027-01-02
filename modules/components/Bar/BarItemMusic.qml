import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    property string fallbackStyle: "pill"

    readonly property var styles: ["pill", "develop", "shape", "split"]
    readonly property string style: {
        const s = BarLayout.opt(root.itemId, "style") ?? root.fallbackStyle
        return root.styles.indexOf(s) >= 0 ? s : "pill"
    }
    readonly property bool hideIdle: BarLayout.opt(root.itemId, "hideIdle") === true

    readonly property bool hasTrack: ServiceMusic.activePlayer !== null
    readonly property bool playing: ServiceMusic.isPlaying
    readonly property string title: ServiceMusic.activeTrack?.title ?? ""
    readonly property string artist: ServiceMusic.activeTrack?.artist ?? ""
    readonly property string artUrl: ServiceMusic.activeTrack?.artUrl ?? ""
    readonly property real elapsed: ServiceMusic.activePlayer?.position ?? 0
    readonly property real progress: {
        const len = ServiceMusic.trackLength
        if (len <= 0)
            return 0
        return Math.max(0, Math.min(1, root.elapsed / len))
    }

    readonly property var panelKinds: ({ pill: "musicPoster", poster: "musicPoster", dial: "musicDial",
                                         sources: "musicSources", beads: "musicBeads",
                                         develop: "musicDevelop", shape: "musicShape", split: "musicPoster" })
    readonly property string panelKind: {
        const p = BarLayout.opt(root.itemId, "panel") ?? "match"
        if (root.panelKinds[p] !== undefined)
            return root.panelKinds[p]
        return root.panelKinds[root.style] ?? "musicPoster"
    }

    readonly property bool inDock: root.host && root.host.iconSize ? true : false
    readonly property real h: root.inDock ? root.host.iconSize + 14 : Appearance.size.barHeight
    readonly property real art: Math.max(20, Math.min(30, root.h - 18))

    readonly property bool shown: root.hasTrack || !root.hideIdle
    readonly property bool vertical: !!root.host && root.host.vertical === true
    readonly property bool verticalReady: false

    implicitWidth: face.item ? face.item.implicitWidth : 0
    implicitHeight: root.h

    Loader {
        id: face
        anchors.centerIn: parent
        sourceComponent: {
            if (!root.hasTrack)
                return idleComp
            switch (root.style) {
            case "develop": return developComp
            case "shape":   return shapeComp
            case "split":   return splitComp
            }
            return pillComp
        }
    }

    HoverHandler {
        onHoveredChanged: {
            if (hovered && root.host)
                root.host.hoverOpen(root.panelKind, root)
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: ServiceMusic.togglePlaying()
    }

    component Art: ClippingWrapperRectangle {
        id: artBox
        property real side: root.art
        implicitWidth: artBox.side
        implicitHeight: artBox.side
        radius: 8
        color: Colors.surfaceContainerHighest

        Item {
            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "music_note"
                iconSize: Math.round(artBox.side * 0.55)
                customColor: Colors.outline
                visible: root.artUrl === ""
            }

            SwapImage {
                anchors.fill: parent
                source: root.artUrl
                decode: 96
            }
        }
    }

    component Btn: Rectangle {
        id: btn
        property string icon: ""
        property bool primary: false
        property real side: 26
        property bool usable: true
        readonly property string heroShape: "circle"
        readonly property color heroColor: btn.color
        readonly property string heroIcon: btn.icon
        readonly property color heroIconColor: btnIcon.customColor
        readonly property real heroIconSize: btnIcon.iconSize
        readonly property real heroIconFill: 0
        signal tapped

        implicitWidth: btn.side
        implicitHeight: btn.side
        radius: btn.side / 2
        opacity: btn.usable ? 1 : 0.5
        color: btn.primary ? (btnArea.containsMouse ? Colors.primary : Colors.primaryContainer)
                           : (btnArea.containsMouse ? Qt.alpha(Colors.primary, 0.14) : "transparent")
        Behavior on color { EffectsColorAnim {} }

        MaterialIconSymbol {
            id: btnIcon
            anchors.centerIn: parent
            content: btn.icon
            iconSize: Math.round(btn.side * 0.62)
            customColor: btn.primary ? (btnArea.containsMouse ? Colors.primaryText : Colors.primaryContainerText)
                                     : (btnArea.containsMouse ? Colors.primary : Colors.outline)
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.tapped()
        }
    }

    Component {
        id: idleComp
        RowLayout {
            spacing: 8
            HeroTag { key: "idleIcon"; item: idleIcon; owner: root }
            HeroTag { key: "idleText"; item: idleText; owner: root }
            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: idleIcon
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 12
                color: Colors.surfaceContainerHigh
                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: "music_off"
                    iconSize: 14
                    customColor: Colors.outline
                }
            }
            CustomText {
                id: idleText
                content: "Nothing playing"
                size: 12
                weight: 500
                customColor: Colors.outline
            }
        }
    }

    Component {
        id: pillComp
        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            implicitWidth: pillRow.implicitWidth + 10
            implicitHeight: root.h - 10
            radius: implicitHeight / 2
            color: Colors.surfaceContainerHigh

            RowLayout {
                id: pillRow
                anchors.verticalCenter: parent.verticalCenter
                x: 5
                spacing: 6
                HeroTag { key: "art"; item: pillArt; owner: root }
                HeroTag { key: "title"; item: pillTitle; owner: root }
                HeroTag { key: "artist"; item: pillArtist; owner: root }
                Art {
                    id: pillArt
                    side: root.h - 18
                    radius: (root.h - 18) / 2
                }
                ColumnLayout {
                    spacing: -1
                    CustomMarqueeText {
                        id: pillTitle
                        Layout.preferredWidth: Math.min(implicitWidth, 110)
                        content: root.inDock || root.artist === "" ? root.title : root.title + "  —  " + root.artist
                        size: 12
                        weight: 600
                        customColor: Colors.surfaceText
                        scrolling: root.playing
                    }
                    CustomText {
                        id: pillArtist
                        Layout.maximumWidth: 110
                        visible: root.inDock && root.artist !== ""
                        content: root.artist
                        size: 10
                        customColor: Colors.outline
                        elide: Text.ElideRight
                    }
                }
                HeroTag { key: "prev"; item: pillPrev; owner: root }
                HeroTag { key: "play"; item: pillPlay; owner: root }
                HeroTag { key: "next"; item: pillNext; owner: root }
                Btn { id: pillPrev; icon: "skip_previous"; usable: ServiceMusic.canGoPrevious; onTapped: ServiceMusic.previous() }
                Btn {
                    id: pillPlay
                    icon: root.playing ? "pause" : "play_arrow"
                    primary: true
                    side: 28
                    usable: ServiceMusic.canTogglePlaying
                    onTapped: ServiceMusic.togglePlaying()
                }
                Btn { id: pillNext; icon: "skip_next"; usable: ServiceMusic.canGoNext; onTapped: ServiceMusic.next() }
            }
        }
    }

    component SplitSeg: Rectangle {
        id: seg
        property string icon: ""
        property bool accent: false
        property bool selected: false
        property bool last: false
        property real baseWidth: 34
        property real squeeze: 0
        property bool usable: true
        readonly property string heroShape: "square"
        readonly property color heroColor: seg.color
        readonly property string heroIcon: seg.icon
        readonly property color heroIconColor: seg.onBase
        readonly property real heroIconSize: Math.round(seg.height * 0.7)
        readonly property real heroIconFill: 1
        readonly property bool pressed: segArea.pressed
        readonly property real full: seg.height / 2
        property real inner: seg.pressed || seg.selected ? seg.full : 5
        signal tapped

        Behavior on inner { SpatialAnim { speed: "fast" } }
        Behavior on width { SpatialAnim { speed: "fast" } }

        opacity: seg.usable ? 1 : 0.5
        width: seg.baseWidth + (seg.pressed ? 10 : 0) - seg.squeeze
        topLeftRadius: seg.inner
        bottomLeftRadius: seg.inner
        topRightRadius: seg.last ? seg.full : seg.inner
        bottomRightRadius: seg.last ? seg.full : seg.inner

        readonly property color base: seg.accent ? Colors.primary : Colors.secondaryContainer
        readonly property color onBase: seg.accent ? Colors.primaryText : Colors.secondaryContainerText
        color: segArea.containsMouse ? Qt.tint(seg.base, Qt.alpha(seg.onBase, seg.pressed ? 0.12 : 0.08)) : seg.base
        Behavior on color { EffectsColorAnim {} }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: seg.icon
            iconSize: Math.round(seg.height * 0.7)
            fill: 1
            customColor: seg.onBase
        }

        MouseArea {
            id: segArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: seg.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: seg.tapped()
        }
    }

    Component {
        id: splitComp
        Row {
            id: split
            spacing: 2
            readonly property real segH: root.h - 8

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: leadRow.implicitWidth + 14
                height: split.segH
                topLeftRadius: split.segH / 2
                bottomLeftRadius: split.segH / 2
                topRightRadius: 5
                bottomRightRadius: 5
                color: Colors.secondaryContainer

                RowLayout {
                    id: leadRow
                    anchors.verticalCenter: parent.verticalCenter
                    x: 4
                    spacing: 7
                    HeroTag { key: "art"; item: splitArt; owner: root }
                    HeroTag { key: "title"; item: splitTitle; owner: root }
                    Art {
                        id: splitArt
                        side: split.segH - 8
                        radius: (split.segH - 8) / 2
                    }
                    CustomMarqueeText {
                        id: splitTitle
                        Layout.preferredWidth: Math.min(implicitWidth, 118)
                        content: root.inDock || root.artist === "" ? root.title : root.title + "  ·  " + root.artist
                        size: 12
                        weight: 600
                        customColor: Colors.secondaryContainerText
                        scrolling: root.playing
                    }
                }
            }

            HeroTag { key: "prev"; item: prevSeg; owner: root }
            HeroTag { key: "play"; item: playSeg; owner: root }
            HeroTag { key: "next"; item: nextSeg; owner: root }

            SplitSeg {
                id: prevSeg
                height: split.segH
                icon: "skip_previous"
                squeeze: playSeg.pressed ? 5 : 0
                usable: ServiceMusic.canGoPrevious
                onTapped: ServiceMusic.previous()
            }
            SplitSeg {
                id: playSeg
                height: split.segH
                baseWidth: 44
                accent: true
                selected: root.playing
                icon: root.playing ? "pause" : "play_arrow"
                squeeze: prevSeg.pressed || nextSeg.pressed ? 10 : 0
                usable: ServiceMusic.canTogglePlaying
                onTapped: ServiceMusic.togglePlaying()
            }
            SplitSeg {
                id: nextSeg
                height: split.segH
                last: true
                icon: "skip_next"
                squeeze: playSeg.pressed ? 5 : 0
                usable: ServiceMusic.canGoNext
                onTapped: ServiceMusic.next()
            }
        }
    }

    readonly property string displayFamily: SettingsConfig.general?.displayFont || "Titan One"

    Component {
        id: developComp
        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            implicitWidth: devRow.implicitWidth + 17
            implicitHeight: root.h - 10
            radius: implicitHeight / 2
            color: Colors.surfaceContainerHigh

            RowLayout {
                id: devRow
                anchors.verticalCenter: parent.verticalCenter
                x: 3
                spacing: 9

                HeroTag { key: "art"; item: devArt; owner: root }
                HeroTag { key: "title"; item: devTitle; owner: root }
                HeroTag { key: "artist"; item: devArtist; owner: root }

                MusicDevelopArt {
                    id: devArt
                    Layout.preferredWidth: Math.round((root.h - 16) * 3)
                    Layout.preferredHeight: root.h - 16
                    cornerRadius: (root.h - 16) / 2
                    progress: root.progress
                    decode: 160
                    opacity: root.playing ? 1 : 0.6
                    Behavior on opacity { EffectsAnim {} }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "pause"
                        iconSize: 16
                        fill: 1
                        customColor: "white"
                        visible: !root.playing
                    }
                }
                CustomText {
                    id: devTitle
                    Layout.maximumWidth: 130
                    content: root.title
                    size: 12
                    weight: 600
                    customColor: root.playing ? Colors.surfaceText : Colors.outline
                }
                CustomText {
                    id: devArtist
                    Layout.maximumWidth: 100
                    visible: !root.inDock && root.artist !== ""
                    content: root.artist
                    size: 12
                    weight: 400
                    customColor: Colors.outline
                }
            }
        }
    }

    Component {
        id: shapeComp
        Item {
            implicitWidth: shapeRow.implicitWidth + 6
            implicitHeight: root.h - 8

            RowLayout {
                id: shapeRow
                anchors.verticalCenter: parent.verticalCenter
                x: 2
                spacing: 9

                HeroTag { key: "art"; item: shapeArt; owner: root }
                HeroTag { key: "title"; item: shapeTitle; owner: root }
                HeroTag { key: "artist"; item: shapeArtist; owner: root }

                MusicShapeArt {
                    id: shapeArt
                    Layout.preferredWidth: root.h - 10
                    Layout.preferredHeight: root.h - 10
                    decode: 96
                    round: !root.playing
                    dim: root.playing ? 0 : 1
                }
                CustomText {
                    id: shapeTitle
                    Layout.maximumWidth: 140
                    content: root.title
                    size: 12
                    weight: 600
                    customColor: root.playing ? Colors.surfaceText : Colors.outline
                }
                CustomText {
                    id: shapeArtist
                    Layout.maximumWidth: 100
                    visible: !root.inDock && root.artist !== ""
                    content: root.artist
                    size: 12
                    weight: 400
                    customColor: Colors.outline
                }
            }
        }
    }
}
