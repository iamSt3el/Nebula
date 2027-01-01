import QtQuick
import qs.modules.utils

Item {
    id: member

    required property string itemId
    required property int index
    required property bool leaving
    required property BarLane flow
    required property Item host
    property bool vertical: false
    property real crossSize: 0
    property real origin: 0
    property real arriveT: 1
    property bool lingering: false
    property bool solo: false

    signal gone(string id)

    readonly property Item loaderItem: memberLoader.item
    readonly property bool loaded: memberLoader.status === Loader.Ready && memberLoader.item !== null
    readonly property bool itemShown: member.loaded && memberLoader.item.shown !== false
    readonly property bool wanted: !member.leaving && member.itemShown
    readonly property BarDot dot: BarDot {
        onEmptied: if (member.leaving) member.gone(member.itemId)
    }
    readonly property real pc: Math.max(0, member.dot.room)
    readonly property bool innerMoving: member.loaded && memberLoader.item.dotMoving === true

    readonly property real liveW: member.loaded ? memberLoader.item.implicitWidth : 0
    readonly property real liveH: member.loaded ? memberLoader.item.implicitHeight : 0
    property real keptW: 0
    property real keptH: 0
    readonly property bool keeping: !member.itemShown && member.pc > 0.001
    readonly property real itemW: member.keeping ? member.keptW : member.liveW
    readonly property real itemH: member.keeping ? member.keptH : member.liveH

    readonly property real fullW: member.vertical ? member.itemH : member.itemW
    readonly property real cross: member.vertical ? member.itemW : member.itemH
    readonly property real span: member.fullW * member.pc
    readonly property bool arriving: member.dot.room !== 1 || member.dot.shape !== 1
    readonly property bool narrow: member.fullW <= (member.host ? member.host.barH ?? 40 : 40) + 1
    readonly property bool selfArrives: member.loaded && memberLoader.item.arriveOwn === true
    readonly property real ownU: Math.max(0, member.dot.shape)
    readonly property real growU: member.ownU * member.arriveT
    readonly property real at: member.flow.lay.xs[member.index] ?? 0
    readonly property real along: member.origin + member.at + (member.span - member.fullW) / 2

    function keep() {
        if (!member || !member.itemShown)
            return
        member.keptW = member.liveW
        member.keptH = member.liveH
    }

    onLiveWChanged: Qt.callLater(member.keep)
    onLiveHChanged: Qt.callLater(member.keep)
    onItemShownChanged: Qt.callLater(member.keep)
    onWantedChanged: member.flow.follow(member)
    Component.onCompleted: member.flow.follow(member)

    visible: member.pc > 0.001
    x: member.vertical ? 0 : member.at
    y: member.vertical ? member.at : 0
    width: member.vertical ? member.crossSize : member.span
    height: member.vertical ? member.span : member.crossSize
    clip: member.arriving && !member.narrow && !member.selfArrives

    Rectangle {
        anchors.fill: memberLoader
        visible: BarLayout.tintOwner(member.itemId) !== ""
        radius: Math.min(width, height) / 2
        color: BarLayout.tintHover(member.itemId)
        opacity: memberHover.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    HoverHandler {
        id: memberHover
    }

    Loader {
        id: memberLoader
        anchors.centerIn: parent
        anchors.alignWhenCentered: !member.arriving
        source: Qt.resolvedUrl(BarLayout.fileFor(member.itemId))
        width: member.itemW
        height: member.itemH
        visible: member.itemShown || (member.loaded && memberLoader.item.lingering !== undefined)
        opacity: member.selfArrives ? 1 : member.dot.fade(member.solo ? member.growU : member.ownU, member.narrow)
        onLoaded: {
            item.host = member.host
            if ("itemId" in item)
                item.itemId = member.itemId
            if ("arriveT" in item)
                item.arriveT = Qt.binding(() => member.growU)
            if ("lingering" in item)
                item.lingering = Qt.binding(() => member.lingering && member.pc > 0.001)
        }
    }
}
