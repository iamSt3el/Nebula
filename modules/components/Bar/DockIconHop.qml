import QtQuick
import qs.modules.settings

Item {
    id: hop

    required property Item host
    property Item item: null
    property Item head: null
    property real seat: 0
    property bool owns: false
    property bool landed: false
    property bool measured: false
    property bool rebase: false
    property real turn: 0
    property rect offset: Qt.rect(0, 0, 0, 0)
    property rect dockRect: Qt.rect(0, 0, 0, 0)
    property rect headRect: Qt.rect(0, 0, 0, 0)
    readonly property bool inbound: seatAnim.to === 1

    z: hop.inbound ? 1 : 0
    x: hop.dockRect.x + (hop.headRect.x - hop.dockRect.x) * hop.seat
    y: hop.dockRect.y + (hop.headRect.y - hop.dockRect.y) * hop.seat
    width: hop.dockRect.width + (hop.headRect.width - hop.dockRect.width) * hop.seat
    height: hop.dockRect.height + (hop.headRect.height - hop.dockRect.height) * hop.seat

    function measure() {
        if (!hop.item) {
            hop.host.dropHop(hop)
            return
        }
        const r = hop.host.mapFromItem(hop.item, 0, 0, hop.item.width, hop.item.height)
        hop.dockRect = Qt.rect(r.x, r.y, r.width, r.height)
        if (hop.measured && !hop.inbound)
            return
        const h = hop.host.dockHead()
        if (!h || h.width <= 0)
            return
        const g = hop.host.mapFromItem(h, 0, 0, h.width, h.height)
        if (hop.head && (hop.head !== h || hop.rebase)) {
            hop.offset = Qt.rect(hop.headRect.x - g.x, hop.headRect.y - g.y, hop.headRect.width - g.width, hop.headRect.height - g.height)
            turnAnim.restart()
        }
        hop.rebase = false
        hop.head = h
        const o = hop.offset
        const k = hop.turn
        hop.headRect = Qt.rect(g.x + o.x * k, g.y + o.y * k, g.width + o.width * k, g.height + o.height * k)
        hop.measured = true
    }

    function go(to, owns, duration) {
        hop.owns = owns
        if (seatAnim.to === to && (seatAnim.running || hop.landed))
            return
        lingerTimer.stop()
        seatAnim.stop()
        hop.rebase = to === 1 && seatAnim.to === 0
        hop.landed = false
        seatAnim.to = to
        seatAnim.duration = Math.max(1, duration)
        seatAnim.start()
    }

    NumberAnimation {
        id: seatAnim
        target: hop
        property: "seat"
        to: -1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
        onFinished: {
            hop.landed = true
            if (hop.inbound)
                hop.host.hopSeated(hop)
            lingerTimer.restart()
        }
    }

    NumberAnimation {
        id: turnAnim
        target: hop
        property: "turn"
        from: 1
        to: 0
        duration: M3Motion.swap.slideDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.morph.curve
    }

    Timer {
        id: lingerTimer
        interval: M3Motion.hero.linger
        onTriggered: hop.host.dropHop(hop)
    }

    FrameAnimation {
        running: true
        onTriggered: hop.measure()
    }

    ShaderEffectSource {
        visible: false
        width: 0
        height: 0
        live: false
        sourceItem: hop.item
        hideSource: !hop.landed || hop.inbound
    }

    ShaderEffectSource {
        visible: false
        width: 0
        height: 0
        live: false
        sourceItem: hop.head
        hideSource: hop.owns && !hop.landed
    }

    Image {
        anchors.fill: parent
        visible: hop.measured
        source: hop.item ? hop.item.source : ""
        sourceSize.width: 96
        sourceSize.height: 96
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
    }
}
