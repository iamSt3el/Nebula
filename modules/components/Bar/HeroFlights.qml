import Quickshell.Widgets
import QtQuick
import Nebula
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: flights

    required property Item block
    required property Item box

    property real t: 0
    property real span: 1
    property bool rising: true
    property real fromT: 0
    property real fromP: 0
    readonly property real floatP: flights.rising
        ? flights.fromP + (1 - flights.fromP) * flights.block.emph((flights.t - flights.fromT) / Math.max(0.001, 1 - flights.fromT))
        : flights.fromP * (1 - flights.block.emph((flights.fromT - flights.t) / Math.max(0.001, flights.fromT)))
    readonly property var pose: flights.block.pouring ? flights.block.pourPose : null
    function reach(r, along) {
        const b = flights.block
        const q = flights.pose
        if (!q)
            return flights.p
        if (along)
            return q.wide
        const c = b.vertical ? r.x + r.width / 2 : r.y + r.height / 2
        const d = (b.far ? b.barH - c : c) - b.barH - b.floatGap
        const f = Math.max(0, Math.min(1, d / Math.max(1, b.gooH)))
        const half = b.pourLayer.size * 0.342
        const near = (b.barH / 2 + b.floatGap + half) * (1 - f)
        const far = Math.max(1, b.gooH + b.floatGap + b.barH / 2 - half) * f
        return (q.near * near + q.far * far) / Math.max(1, near + far)
    }
    readonly property real p: flights.pose ? flights.pose.far : flights.block.floating ? flights.floatP
        : Math.max(0, Math.min(1, (flights.block.tabH - flights.block.barH) / Math.max(1, flights.span)))
    property var pairs: []
    property string owner: ""
    property string kind: ""
    property bool keeps: false
    readonly property bool flying: flightAnim.running
    property var held: []
    property bool linger: false
    property int retries: 0
    property var passed: []
    property rect passedRect: Qt.rect(0, 0, 0, 0)

    onPChanged: {
        if (!flightAnim.running || flights.block.floating)
            return
        if (flightAnim.to === 0 ? flights.p <= 0.001 : flights.p >= 0.999)
            flightAnim.complete()
    }

    onFlyingChanged: {
        if (flights.flying) {
            lingerTimer.stop()
            flights.linger = false
            return
        }
        const landedOpen = flightAnim.to === 1 && flights.block.shownKind !== ""
        flights.held = landedOpen && flights.keeps ? flights.pairs.map(q => q.src).filter(s => !!s) : []
        if (flights.pairs.length === 0)
            return
        if (landedOpen)
            flights.pairs.forEach(q => { if (q.tag) q.tag.landed() })
        flights.linger = true
        lingerTimer.restart()
    }

    Timer {
        id: lingerTimer
        interval: M3Motion.hero.linger
        onTriggered: {
            flights.linger = false
            if (!flights.flying)
                flights.pairs = []
        }
    }

    NumberAnimation {
        id: flightAnim
        target: flights
        property: "t"
        easing.type: Easing.Linear
    }

    Timer {
        id: retryTimer
        interval: 16
        onTriggered: {
            const b = flights.block
            if (b.shownKind !== "" && b.shownKind === flights.kind && !flightAnim.running)
                flights.fly(true)
            else
                flights.retries = 0
        }
    }

    function under(item, anc) {
        for (let q = item; q; q = q.parent) {
            if (q === anc)
                return true
        }
        return false
    }

    function aim(rising, t, p) {
        flights.fromP = p
        flights.fromT = t
        flights.rising = rising
    }

    function settle(to) {
        flights.retries = 0
        flights.passed = []
        flights.held = []
        flights.aim(true, to, to)
        flights.t = to
        flights.pairs = []
    }

    function release() {
        flights.keeps = false
        flights.held = []
    }

    function reset() {
        flightAnim.stop()
        flights.clearHops()
        flights.aim(true, 0, 0)
        flights.t = 0
        flights.pairs = []
    }

    function shownChanged(swap) {
        const b = flights.block
        const docked = flights.dockKinds.indexOf(flights.kind) >= 0 && flights.dockKinds.indexOf(b.shownKind) >= 0
        if (swap && !docked)
            flights.release()
        if (b.shownKind !== "") {
            flights.owner = b.openerId !== "" ? b.openerId : b.heroOpener
            flights.kind = b.shownKind
        }
        if (b.shownKind !== "" && !swap) {
            if (!flightAnim.running) {
                flights.aim(true, 0, 0)
                flights.t = 0
            }
            flights.retries = 0
            Qt.callLater(() => flights.fly(true))
        } else if (b.shownKind === "" && flights.kind !== "") {
            flights.fly(false)
        }
    }

    readonly property var dockKinds: ["dockPreview", "dockMenu"]
    property var hops: []

    Component {
        id: hopComp
        DockIconHop { host: flights }
    }

    function dockSlot() {
        return flights.block.slots.find(s => s.kind === flights.kind && s.item) ?? null
    }

    function dockHead() {
        const slot = flights.dockKinds.indexOf(flights.kind) >= 0 ? flights.dockSlot() : null
        if (!slot)
            return null
        const tag = GlobalStates.heroTags.find(tg => tg.target && tg.key === "dockIcon" && tg.item
            && flights.under(tg.item, slot))
        return tag ? tag.item : null
    }

    function dockIcon() {
        const tag = GlobalStates.heroTags.find(tg => !tg.target && tg.key === "dockIcon" && tg.item && tg.item.visible
            && tg.owner && tg.owner.host === flights.block)
        return tag ? tag.item : null
    }

    function sendHop(item, seat, to, owns, duration) {
        let h = flights.hops.find(x => x.item === item)
        if (!h) {
            h = hopComp.createObject(flights, { item: item, seat: seat })
            h.measure()
            flights.hops = flights.hops.concat([h])
        }
        h.go(to, owns, duration)
    }

    function dropHop(h) {
        flights.hops = flights.hops.filter(x => x !== h)
        h.destroy()
    }

    function clearHops() {
        const old = flights.hops
        flights.hops = []
        old.forEach(h => h.destroy())
    }

    function hopSeated(h) {
        if (flights.dockKinds.indexOf(flights.block.shownKind) >= 0)
            flights.held = [h.item]
    }

    function swapDock() {
        const b = flights.block
        if (!b.sharedMotion || b.quickMotion || flights.dockKinds.indexOf(flights.kind) < 0)
            return
        const open = b.shownKind !== ""
        const item = flights.dockIcon()
        const pair = flights.flying ? flights.pairs.find(q => q.src && q.tag && q.tag.key === "dockIcon") : null
        const from = pair ? pair.src : flights.held.find(i => !!i) ?? null
        if (from === item || !from && flights.hops.length === 0)
            return
        const seat = pair ? flights.p : 1
        const ms = open ? M3Motion.swap.slideDuration : b.spanDuration
        if (from)
            flights.sendHop(from, seat, 0, false, ms)
        flights.hops.filter(h => h.item !== item).forEach(h => h.go(0, false, ms))
        if (open && item)
            flights.sendHop(item, 0, 1, true, ms)
        flights.pairs = []
        flights.linger = false
        flightAnim.stop()
        flights.settle(open ? 1 : 0)
        const slot = flights.dockSlot()
        if (open && slot)
            slot.refresh()
    }

    function flyHops(opening) {
        const b = flights.block
        if (flights.hops.length === 0 || flights.dockKinds.indexOf(flights.kind) < 0)
            return false
        const item = flights.dockIcon()
        if (opening) {
            if (!item || !flights.dockHead())
                return false
            flights.sendHop(item, 0, 1, true, M3Motion.swap.slideDuration)
        } else {
            const own = flights.hops.find(h => h.item === item && h.inbound && !h.landed)
            if (!own)
                return false
            own.go(0, true, b.floating ? M3Motion.morph.closeDuration : b.spanDuration)
        }
        flights.settle(opening ? 1 : 0)
        return true
    }

    function pairsFromHandoff(slot, tags) {
        const out = []
        const o = flights.passedRect
        for (const h of flights.passed) {
            const d = tags.find(tg => tg.target && tg.key === h.key && tg.item && tg.item.visible && flights.under(tg.item, slot))
            if (h.free && d && d.item.width > 0 && h.rect.width > 0)
                out.push({ src: null, url: h.url, grab: h.grab, dst: d.item, clip: null, clipR: 0, abs: h.rect })
            else if (d && d.item.width > 0 && h.rect.width > 0 && o.width > 0 && o.height > 0)
                out.push({ src: null, url: h.url, grab: h.grab, dst: d.item, clip: null, clipR: 0,
                           rel: Qt.rect((h.rect.x - o.x) / o.width, (h.rect.y - o.y) / o.height,
                                        h.rect.width / o.width, h.rect.height / o.height) })
        }
        return out
    }

    function pairsFromItem(slot, tags) {
        const b = flights.block
        const out = []
        for (const s of tags) {
            if (s.target || !s.key || s.key === "-" || !s.item || !s.owner || s.owner.host !== b || s.owner.itemId !== flights.owner)
                continue
            const d = tags.find(tg => tg.target && tg.key === s.key && tg.item && tg.item.visible && flights.under(tg.item, slot))
            if (d && s.item.visible && s.item.width > 0 && d.item.width > 0)
                out.push({ src: s.item, dst: d.item, clip: d.clip ?? null, clipR: d.clipRadius ?? 0, tag: d, fallback: s.key === "heading" })
        }
        return out.filter(q => !q.fallback || !out.some(o => !o.fallback && o.src === q.src))
    }

    function fly(opening) {
        const b = flights.block
        const to = opening ? 1 : 0
        flightAnim.stop()
        if (!opening)
            flights.passed = []
        if (!b.sharedMotion || b.quickMotion || b.panelSwap) {
            flights.clearHops()
            flights.settle(to)
            return
        }
        if (flights.flyHops(opening))
            return
        const slot = b.slots.find(s => s.kind === flights.kind && s.item)
        const tags = GlobalStates.heroTags
        const found = !slot ? [] : flights.passed.length > 0 ? flights.pairsFromHandoff(slot, tags) : flights.pairsFromItem(slot, tags)
        if (found.length === 0) {
            if (opening && slot && flights.retries < 3) {
                flights.retries++
                retryTimer.restart()
                return
            }
            flights.settle(to)
            return
        }
        flights.retries = 0
        flights.passed = []
        flights.pairs = found
        flights.keeps = opening
        flights.aim(opening, flights.t, flights.p)
        flightAnim.from = flights.t
        flightAnim.to = to
        flightAnim.duration = b.floating
            ? (opening ? M3Motion.morph.openDuration : M3Motion.morph.closeDuration)
            : Math.max(1, b.spanDuration) + (opening ? b.sealLead ?? 0 : 0)
        flightAnim.start()
    }

    z: 60
    width: flights.block.vertical ? flights.block.height : flights.block.width
    height: flights.block.vertical ? flights.block.width : flights.block.height
    visible: flights.flying || flights.linger || flights.hops.length > 0
    transform: flights.block.vertical ? [flip] : []

    Matrix4x4 { id: flip; matrix: Qt.matrix4x4(0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

    Repeater {
        model: flights.held

        delegate: ShaderEffectSource {
            required property var modelData
            visible: false
            width: 0
            height: 0
            live: false
            sourceItem: modelData
            hideSource: true
        }
    }

    Repeater {
        model: flights.flying || flights.linger ? flights.pairs : []

        delegate: Item {
            id: flight
            required property var modelData
            property rect sr: Qt.rect(0, 0, 1, 1)
            property rect dr: Qt.rect(0, 0, 1, 1)
            property rect cr: Qt.rect(0, 0, 0, 0)
            property rect sLocal: Qt.rect(0, 0, 0, 0)
            property rect dLocal: Qt.rect(0, 0, 0, 0)

            z: -Math.round(flight.dr.width * flight.dr.height)

            function tight(item) {
                const cw = item.contentWidth
                if (cw === undefined || cw <= 0 || cw >= item.width - 1)
                    return Qt.rect(0, 0, 0, 0)
                const ha = item.horizontalAlignment
                const ox = ha === Text.AlignHCenter ? (item.width - cw) / 2 : ha === Text.AlignRight ? item.width - cw : 0
                return Qt.rect(ox, 0, cw, item.height)
            }

            function mapped(item, local) {
                return local.width > 0 ? flights.mapFromItem(item, local.x, local.y, local.width, local.height)
                                       : flights.mapFromItem(item, 0, 0, item.width, item.height)
            }
            property real cornerR: 0
            readonly property bool clipped: !!flight.modelData.clip && flight.cr.width > 0
            readonly property real p: flights.p
            readonly property real k: Math.max(0, Math.min(1, (flight.p - M3Motion.hero.fadeFrom) / M3Motion.hero.fadeSpan))
            function fit(r) {
                const a = r.width / Math.max(1, r.height)
                const w = Math.min(flight.width, flight.height * a)
                const h = w / Math.max(0.001, a)
                return Qt.rect((flight.width - w) / 2, (flight.height - h) / 2, w, h)
            }
            readonly property rect srcBox: flight.fit(flight.sr)
            readonly property rect dstBox: flight.fit(flight.dr)

            property bool measured: false
            readonly property bool holdDst: flight.measured && !flights.block.floating && flights.block.shownKind === ""
            readonly property bool still: !!flight.modelData.url

            function measure() {
                const s = flight.modelData.src, d = flight.modelData.dst
                if ((!s && !flight.still) || !d)
                    return
                if (flight.still && flight.modelData.abs) {
                    const a = flight.modelData.abs
                    flight.sr = flights.mapFromItem(null, a.x, a.y, a.width, a.height)
                } else if (flight.still) {
                    const r = flight.modelData.rel
                    const bx = flights.mapFromItem(flights.box, 0, 0, flights.box.width, flights.box.height)
                    flight.sr = Qt.rect(bx.x + r.x * bx.width, bx.y + r.y * bx.height, r.width * bx.width, r.height * bx.height)
                } else {
                    flight.sLocal = flight.tight(s)
                    flight.sr = flight.mapped(s, flight.sLocal)
                }
                if (flight.holdDst)
                    return
                flight.dLocal = flight.tight(d)
                flight.dr = flight.mapped(d, flight.dLocal)
                flight.measured = true
                const c = flight.modelData.clip
                if (!c)
                    return
                flight.cr = flights.mapFromItem(c, 0, 0, c.width, c.height)
                flight.cornerR = flight.modelData.clipR * flights.mapFromItem(d, 0, 0, d.width, 1).width / Math.max(0.001, d.width)
            }

            Component.onCompleted: flight.measure()

            FrameAnimation {
                running: flights.flying
                onTriggered: flight.measure()
            }

            x: flight.sr.x + (flight.dr.x - flight.sr.x) * flights.reach(flight.dr, !flights.block.vertical)
            y: flight.sr.y + (flight.dr.y - flight.sr.y) * flights.reach(flight.dr, flights.block.vertical)
            width: flight.sr.width + (flight.dr.width - flight.sr.width) * flight.p
            height: flight.sr.height + (flight.dr.height - flight.sr.height) * flight.p

            Image {
                visible: flight.still
                x: flight.srcBox.x
                y: flight.srcBox.y
                width: flight.srcBox.width
                height: flight.srcBox.height
                source: flight.still ? flight.modelData.url : ""
                smooth: true
                mipmap: true
                cache: false
                opacity: 1 - flight.k
            }

            readonly property Item srcItem: flight.modelData.src ?? null
            readonly property Item dstItem: flight.modelData.dst ?? null
            readonly property bool morphing: !flight.still && !!flight.srcItem && !!flight.dstItem
                && flight.srcItem.heroShape !== undefined && flight.dstItem.heroShape !== undefined

            readonly property bool texting: !flight.still && !flight.morphing && !!flight.srcItem && !!flight.dstItem
                && !!flight.modelData.tag && flight.modelData.tag.textMorph === true
                && flight.srcItem.font !== undefined && flight.dstItem.font !== undefined
            readonly property real sGrow: flight.height / Math.max(1, flight.sr.height)
            readonly property real dGrow: flight.height / Math.max(1, flight.dr.height)

            Item {
                visible: flight.texting
                anchors.fill: parent

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: flight.texting ? flight.srcItem.text : ""
                    color: flight.texting ? flight.srcItem.color : "transparent"
                    renderType: flight.texting ? flight.srcItem.renderType : Text.QtRendering
                    font.family: flight.texting ? flight.srcItem.font.family : ""
                    font.weight: flight.texting ? flight.srcItem.font.weight : Font.Normal
                    font.italic: flight.texting ? flight.srcItem.font.italic : false
                    font.letterSpacing: flight.texting ? flight.srcItem.font.letterSpacing * flight.sGrow : 0
                    font.pixelSize: flight.texting ? Math.max(1, Math.round(flight.srcItem.font.pixelSize * flight.sGrow)) : 12
                    opacity: 1 - flight.k
                }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: flight.texting ? flight.dstItem.text : ""
                    color: flight.texting ? flight.dstItem.color : "transparent"
                    renderType: flight.texting ? flight.dstItem.renderType : Text.QtRendering
                    font.family: flight.texting ? flight.dstItem.font.family : ""
                    font.weight: flight.texting ? flight.dstItem.font.weight : Font.Normal
                    font.italic: flight.texting ? flight.dstItem.font.italic : false
                    font.letterSpacing: flight.texting ? flight.dstItem.font.letterSpacing * flight.dGrow : 0
                    font.pixelSize: flight.texting ? Math.max(1, Math.round(flight.dstItem.font.pixelSize * flight.dGrow)) : 12
                    opacity: flight.k
                }
            }

            Item {
                visible: flight.morphing
                anchors.fill: parent

                ShapePainter {
                    anchors.centerIn: parent
                    width: Math.max(1, Math.round(parent.width))
                    height: Math.max(1, Math.round(parent.height))
                    stretchToFill: true
                    fromShape: flight.morphing ? flight.srcItem.heroShape : "circle"
                    toShape: flight.morphing ? flight.dstItem.heroShape : "circle"
                    progress: flight.p
                    color: flight.morphing ? Qt.tint(flight.srcItem.heroColor, Qt.alpha(flight.dstItem.heroColor, flight.p)) : "transparent"
                }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: !flight.morphing ? "" : flight.p < 0.5 ? flight.srcItem.heroIcon : flight.dstItem.heroIcon
                    iconSize: flight.morphing ? Math.round(flight.srcItem.heroIconSize + (flight.dstItem.heroIconSize - flight.srcItem.heroIconSize) * flight.p) : 12
                    fill: flight.morphing ? (flight.srcItem.heroIconFill ?? 0) + ((flight.dstItem.heroIconFill ?? 0) - (flight.srcItem.heroIconFill ?? 0)) * flight.p : 0
                    customColor: flight.morphing ? Qt.tint(flight.srcItem.heroIconColor, Qt.alpha(flight.dstItem.heroIconColor, flight.p)) : "transparent"
                }
            }

            ShaderEffectSource {
                visible: !flight.still && !flight.morphing && !flight.texting
                x: flight.srcBox.x
                y: flight.srcBox.y
                width: flight.srcBox.width
                height: flight.srcBox.height
                sourceItem: flight.modelData.src
                sourceRect: flight.sLocal
                hideSource: flights.flying
                live: !flight.texting
                smooth: true
                textureSize: Qt.size(Math.max(1, Math.ceil(width)), Math.max(1, Math.ceil(height)))
                opacity: 1 - flight.k
            }

            ClippingRectangle {
                id: dstClip
                visible: !flight.morphing && !flight.texting
                x: flight.clipped ? flight.cr.x - flight.x : flight.dstBox.x
                y: flight.clipped ? flight.cr.y - flight.y : flight.dstBox.y
                width: flight.clipped ? flight.cr.width : flight.dstBox.width
                height: flight.clipped ? flight.cr.height : flight.dstBox.height
                color: "transparent"
                radius: flight.clipped ? flight.cornerR : 0
                opacity: flight.k

                ShaderEffectSource {
                    x: flight.dstBox.x - dstClip.x
                    y: flight.dstBox.y - dstClip.y
                    width: flight.dstBox.width
                    height: flight.dstBox.height
                    sourceItem: flight.modelData.dst
                    sourceRect: flight.dLocal
                    hideSource: flights.flying
                    live: !flight.texting
                    smooth: true
                    mipmap: true
                }
            }
        }
    }
}
