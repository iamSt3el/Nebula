import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import Qt5Compat.GraphicalEffects as GE
import QtQuick.Shapes
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: rowClip

    required property Item block
    required property ListModel itemsModel
    readonly property Repeater repeater: rep

    readonly property real overhang: Math.ceil(Math.abs(rowClip.block.lean) * rowClip.block.barH / 2)
    x: rowClip.block.bodyX - rowClip.overhang
    y: (rowClip.block.far ? -rowClip.block.lineUp : rowClip.block.lineUp) / 2
    width: rowClip.block.bodyW + 2 * rowClip.overhang
    height: rowClip.block.barH
    clip: !rowClip.block.split

    Rectangle {
        x: 2 + rowClip.overhang
        y: (rowClip.block.barH - rowClip.block.bodyH) / 2 + 4
        width: Math.max(0, rowClip.block.bodyW - 4)
        height: Math.max(0, rowClip.block.bodyH - 8)
        radius: rowClip.block.isPill ? Math.min(height / 2, Math.max(0, rowClip.block.pillRadius - 4)) : height / 2
        antialiasing: true
        transform: Matrix4x4 { matrix: rowClip.block.leanMatrix(rowClip.block.barH - 8) }
        color: Qt.alpha(BarLayout.roleColor(rowClip.block.tintRole === "none" ? "primary" : rowClip.block.tintRole), 0.18)
        opacity: rowClip.block.tintShown ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            EffectsAnim { speed: "fast" }
        }
    }

    Item {
        id: row
        x: rowClip.block.pad + rowClip.overhang + rowClip.block.contentShift - rowClip.block.bodyX
        opacity: rowClip.block.bodyFade
        width: rowClip.block.slotLayout.total
        height: rowClip.block.barH

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: glidePill

            readonly property Item target: rowClip.block.glideTarget
            readonly property rect targetRect: {
                const t = glidePill.target
                if (!t || row.width < 0 || rowClip.block.width < 0)
                    return Qt.rect(0, 0, 0, 0)
                let moved = 0
                for (let p = t; p && p !== row; p = p.parent)
                    moved += p.x + p.y + p.width + p.height
                return moved === moved ? t.mapToItem(row, Qt.rect(0, 0, t.width, t.height)) : Qt.rect(0, 0, 0, 0)
            }
            property rect last: Qt.rect(0, 0, 0, 0)
            property real lastRadius: 0
            readonly property bool travelling: glidePill.opacity > 0.05

            onTargetRectChanged: {
                if (!glidePill.target)
                    return
                glidePill.last = glidePill.targetRect
                const own = glidePill.target.radius
                const half = Math.min(glidePill.targetRect.width, glidePill.targetRect.height) / 2
                glidePill.lastRadius = typeof own === "number" ? Math.min(own, half) : half
            }

            x: glidePill.last.x
            y: glidePill.last.y
            width: glidePill.last.width
            height: glidePill.last.height
            radius: rowClip.block.lean !== 0 ? Math.min(glidePill.lastRadius, rowClip.block.pillRadius) : glidePill.lastRadius
            antialiasing: true
            transform: Matrix4x4 { matrix: rowClip.block.leanMatrix(glidePill.height) }
            color: Colors.primaryContainer
            opacity: glidePill.target ? 1 : 0
            visible: glidePill.opacity > 0.01

            Behavior on x { enabled: glidePill.travelling; SpringAnimation { spring: 4.2; damping: 0.36; epsilon: 0.25 } }
            Behavior on y { enabled: glidePill.travelling; SpringAnimation { spring: 4.2; damping: 0.36; epsilon: 0.25 } }
            Behavior on width { enabled: glidePill.travelling; SpringAnimation { spring: 4.2; damping: 0.36; epsilon: 0.25 } }
            Behavior on height { enabled: glidePill.travelling; SpringAnimation { spring: 4.2; damping: 0.36; epsilon: 0.25 } }
            Behavior on radius { enabled: glidePill.travelling; SpringAnimation { spring: 4.2; damping: 0.5; epsilon: 0.25 } }
            Behavior on opacity { EffectsAnim { speed: "fast" } }
        }

        Repeater {
            id: rep
            model: rowClip.itemsModel

            delegate: Item {
                id: slot

                required property string itemId
                required property int index
                required property bool leaving

                readonly property Item loaderItem: loader.item
                readonly property var entry: BarLayout.entry(slot.itemId)
                readonly property bool loaded: loader.status === Loader.Ready && loader.item !== null
                readonly property bool itemShown: slot.loaded && loader.item.shown
                readonly property bool blockEditing: rowClip.block.editing
                property bool ghostFace: false
                readonly property bool ghost: !slot.itemShown && (slot.blockEditing || slot.ghostFace)
                onBlockEditingChanged: slot.readFace()
                onItemShownChanged: {
                    slot.readFace()
                    Qt.callLater(slot.keep)
                }

                function readFace() {
                    if (slot.itemShown)
                        slot.ghostFace = false
                    else if (slot.blockEditing)
                        slot.ghostFace = true
                }

                readonly property bool anchorPin: !!slot.entry && slot.entry.anchor === true
                readonly property bool flexible: slot.loaded && (loader.item.flexible ?? false)
                readonly property real fixedPart: slot.loaded ? (loader.item.fixedPart ?? 0) : 0
                readonly property int listIndex: slot.leaving ? -1 : rowClip.block.itemIds.indexOf(slot.itemId)
                readonly property bool dragged: slot.listIndex >= 0 && !!rowClip.block.editor
                    && rowClip.block.editor.mode === "item" && rowClip.block.editor.fromBlock === rowClip.block.blockId
                    && rowClip.block.editor.fromIndex === slot.listIndex
                readonly property var margin: BarLayout.marginsFor(slot.itemId)
                readonly property string tintRole: BarLayout.itemStyle(slot.itemId, "tint", "none")
                readonly property bool tinted: slot.tintRole !== "none"
                readonly property real chipRadius: BarLayout.itemStyle(slot.itemId, "radius", -1)
                readonly property real liveW: slot.loaded ? loader.item.implicitWidth : 0
                readonly property real liveH: slot.loaded ? loader.item.implicitHeight : 0
                property real keptW: 0
                property real keptH: 0
                readonly property bool keeping: !slot.itemShown && !slot.ghost && slot.pc > 0.001
                readonly property real rawW: slot.keeping ? slot.keptW : slot.liveW
                readonly property real rawH: slot.keeping ? slot.keptH : slot.liveH
                onLiveHChanged: Qt.callLater(slot.keep)

                function keep() {
                    if (!rowClip.block || !slot.itemShown)
                        return
                    slot.keptW = slot.liveW
                    slot.keptH = slot.liveH
                }

                readonly property real edgeHug: slot.loaded ? loader.item.edgeHug ?? 0 : 0
                onEdgeHugChanged: if (rowClip.block) Qt.callLater(rowClip.block.measureEdges)
                readonly property bool turns: slot.loaded && loader.item.rotatesWithBar === true
                readonly property bool upright: rowClip.block.vertical && slot.loaded && !slot.turns
                    && (loader.item.verticalReady === true || slot.rawW <= rowClip.block.barH - 4)
                readonly property bool sideways: rowClip.block.vertical && slot.loaded && !slot.turns && !slot.upright
                readonly property bool fullForm: rowClip.block.vertical && slot.loaded && loader.item.verticalReady !== true
                function noteFull() {
                    if (rowClip.block && slot.fullForm)
                        rowClip.block.noteFull(slot.itemId, slot.liveW)
                }
                onLiveWChanged: {
                    Qt.callLater(slot.keep)
                    if (slot.fullForm)
                        Qt.callLater(slot.noteFull)
                }
                onFullFormChanged: if (slot.fullForm) Qt.callLater(slot.noteFull)
                readonly property real contentWidth: slot.ghost ? 28 : (slot.upright ? slot.rawH : slot.rawW)
                readonly property real contentStart: slot.margin[0] + slot.inset + (slot.innerWidth - slot.contentWidth) / 2
                readonly property real chipWidth: rowClip.block.split
                    ? BarLayout.plateW(slot.itemId, slot.contentWidth, slot.contentHeight, rowClip.block.barH)
                    : BarLayout.chipW(slot.itemId, slot.contentWidth, slot.contentHeight, rowClip.block.barH)
                readonly property real chipHeight: BarLayout.chipH(slot.itemId, slot.contentHeight,
                                                                   rowClip.block.barH, slot.contentWidth)
                readonly property real contentHeight: slot.upright ? slot.rawW : slot.rawH
                readonly property real innerWidth: Math.max(slot.contentWidth, slot.chipWidth)
                readonly property real revealT: GlobalStates.barRevealAt(
                    rowClip.block.absX + slot.x + slot.width / 2, rowClip.block.frameW)
                readonly property bool selected: rowClip.block.editing && !!rowClip.block.editor
                    && rowClip.block.editor.selectedItem === slot.itemId
                readonly property bool isOpener: rowClip.block.clickedKind !== "" && rowClip.block.openerId === slot.itemId

                property bool dotReady: false
                readonly property BarDot dot: BarDot {
                    editing: rowClip.block.editMode
                    reveal: slot.revealT
                    onEmptied: {
                        slot.ghostFace = false
                        if (slot.leaving)
                            rowClip.block.slotGone(slot.itemId)
                    }
                }
                readonly property bool sweptIn: rowClip.block.shownCount === 0 ? rowClip.block.dot.swept : slot.dot.swept
                readonly property bool wanted: !slot.leaving && (slot.itemShown || slot.sweptIn)
                readonly property real pc: Math.max(0, slot.dot.room)
                onWantedChanged: slot.follow()
                Component.onCompleted: {
                    slot.readFace()
                    slot.dotReady = true
                    Qt.callLater(slot.syncExtras)
                    slot.follow()
                }

                function follow() {
                    if (!slot.dotReady || (!slot.wanted && rowClip.block.holds(slot)))
                        return
                    slot.dot.go(slot.wanted, BarLayout.settled && rowClip.block.standing(slot))
                }

                readonly property real fullW: slot.innerWidth + slot.margin[0] + slot.margin[1]
                readonly property bool arriving: slot.dot.room !== 1 || slot.dot.shape !== 1
                readonly property real inset: slot.arriving ? (slot.width - slot.fullW) / 2 : 0
                readonly property bool narrow: slot.fullW <= rowClip.block.barH + 1
                readonly property real growU: Math.max(0, slot.dot.shape) * rowClip.block.shapeT
                readonly property real iconGrow: 0.55 + 0.45 * Math.min(1.04, slot.growU)
                readonly property real contentT: slot.dot.fade(rowClip.block.split ? slot.growU : Math.max(0, slot.dot.shape), slot.narrow)
                readonly property bool innerMoving: slot.loaded && loader.item.dotMoving === true
                readonly property bool selfArrives: slot.loaded && loader.item.arriveOwn === true
                readonly property bool lingers: slot.keeping && slot.loaded && loader.item.lingering !== undefined

                x: rowClip.block.slotLayout.xs[slot.index] ?? 0
                visible: slot.pc > 0.001
                width: slot.fullW * slot.pc
                height: rowClip.block.barH
                clip: slot.arriving && !slot.narrow && !slot.tinted && !slot.selfArrives && !rowClip.block.split
                readonly property bool dimmed: (rowClip.block.spotlitItem !== "" && !slot.selected) || rowClip.block.otherBlockSelected
                readonly property bool covered: rowClip.block.coveredAt(slot.x, slot.width)
                opacity: (slot.dragged || slot.covered ? 0 : 1)
                    * (slot.dimmed ? 0.45 : 1)

                Behavior on opacity {
                    enabled: BarLayout.settled
                    EffectsAnim { speed: "fast" }
                }

                property real flip: 0
                readonly property real nudge: shiftBy.x + slot.flip

                function flipFrom(dx) {
                    flipAnim.stop()
                    slot.flip = Math.abs(dx) < 0.5 ? 0 : dx
                    if (slot.flip !== 0)
                        flipAnim.start()
                }

                NumberAnimation {
                    id: flipAnim
                    target: slot
                    property: "flip"
                    to: 0
                    duration: M3Motion.scaled(380)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3Motion.morph.curve
                }

                transform: [
                    Translate {
                        id: shiftBy
                        x: rowClip.block.slotShift(slot.listIndex)
                        Behavior on x {
                            enabled: BarLayout.settled
                            SpatialAnim { speed: "fast" }
                        }
                    },
                    Translate { x: slot.flip }
                ]

                BarItemPlate {
                    x: slot.margin[0] + slot.inset
                    grow: slot.growU
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.innerWidth
                    height: rowClip.block.barH
                    itemId: slot.itemId
                    contentWidth: slot.contentWidth
                    contentHeight: slot.contentHeight
                    barH: rowClip.block.barH
                    turned: rowClip.block.vertical
                    far: rowClip.block.far
                    fill: slot.loaded && (loader.item.plateShape ?? "") !== "" ? loader.item.plateTone : rowClip.block.plateFill
                    shapeOverride: slot.loaded ? (loader.item.plateShape ?? "") : ""
                    shapeInset: slot.loaded ? (loader.item.plateInset ?? 0) : 0
                    hovered: slotHover.hovered && !BarLayout.isGroup(slot.itemId) && (!slot.loaded || loader.item.hoverPlate !== false)
                    shown: (slot.itemShown || slot.keeping) && rowClip.block.split
                    held: !!rowClip.block.pourHost && slot.loaded && loader.item.pourMeter === rowClip.block.pourHost
                }

                BarItemChip {
                    x: slot.margin[0] + slot.inset
                    grow: slot.growU
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.innerWidth
                    height: rowClip.block.barH
                    itemId: slot.itemId
                    contentWidth: slot.contentWidth
                    contentHeight: slot.contentHeight
                    barH: rowClip.block.barH
                    turned: rowClip.block.vertical
                    shown: (slot.itemShown || slot.keeping) && !rowClip.block.split
                    plateColor: slot.loaded && loader.item.plateOn === true
                                ? loader.item.plateColor : "transparent"
                    hovered: slotHover.hovered && slot.tinted && !BarLayout.isGroup(slot.itemId)
                    lean: rowClip.block.lean
                    leanRadius: rowClip.block.pillRadius
                }

                HoverHandler {
                    id: slotHover
                    enabled: slot.tinted || rowClip.block.split
                }

                readonly property bool glideable: slot.loaded && slot.loaderItem.plateColor !== undefined
                    && slot.loaderItem.hoverPlate !== false && !BarLayout.isGroup(slot.itemId)
                property bool glideMarked: false
                onGlideableChanged: if (!slot.leaving && slot.glideable !== slot.glideMarked) {
                    slot.glideMarked = slot.glideable
                    BarLayout.markGlide(slot.itemId, slot.glideable)
                }
                onLeavingChanged: if (slot.leaving) rowClip.block.glideTo(slot.loaderItem, false)
                Component.onDestruction: {
                    rowClip.block.glideTo(slot.loaderItem, false)
                    if (slot.glideMarked)
                        BarLayout.markGlide(slot.itemId, false)
                }

                HoverHandler {
                    id: glideHover
                    enabled: rowClip.block.glideOn && slot.glideable && slot.itemShown && !slot.leaving && BarLayout.glides(slot.itemId)
                    onHoveredChanged: rowClip.block.glideTo(slot.loaderItem, glideHover.hovered)
                    onEnabledChanged: if (!glideHover.enabled) rowClip.block.glideTo(slot.loaderItem, false)
                }

                readonly property string hoverPanel: BarLayout.openOn(slot.itemId) === "hover"
                    ? BarLayout.followKind(slot.itemId) : ""
                HoverHandler {
                    id: openHover
                    enabled: slot.hoverPanel !== "" && !rowClip.block.editing && slot.loaded && slot.itemShown
                    onHoveredChanged: {
                        if (openHover.hovered)
                            openDelay.restart()
                        else
                            openDelay.stop()
                    }
                }
                Timer {
                    id: openDelay
                    interval: 140
                    onTriggered: if (openHover.hovered && slot.hoverPanel !== "") rowClip.block.hoverOpen(slot.hoverPanel, slot.loaderItem)
                }

                readonly property string clickPanel: !slot.loaded || BarLayout.openOn(slot.itemId) !== "click" ? ""
                    : BarLayout.baseId(slot.itemId) === "clock" ? "calendar"
                    : BarLayout.baseId(slot.itemId) === "music" ? (loader.item.panelKind ?? "")
                    : ""
                MouseArea {
                    anchors.fill: parent
                    enabled: slot.clickPanel !== "" && !rowClip.block.editing && slot.itemShown
                    visible: enabled
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rowClip.block.openPanel(slot.clickPanel, slot.loaderItem)
                }

                HoverHandler {
                    enabled: slot.loaded && slot.itemShown && !rowClip.block.editing && BarLayout.hasOpenChoice(slot.itemId)
                    cursorShape: Qt.PointingHandCursor
                }

                Item {
                    id: holder
                    width: slot.width
                    height: slot.height
                    visible: slot.itemShown || slot.lingers
                    opacity: slot.selfArrives ? 1 : slot.contentT

                    Loader {
                        id: loader
                        readonly property real at: slot.contentStart + (slot.contentWidth - slot.rawW) / 2
                        x: slot.arriving || slot.innerMoving || rowClip.block.arriving ? loader.at : Math.round(loader.at)
                        y: Math.round((rowClip.block.barH - slot.rawH) / 2)
                        transform: slot.upright ? [uprightM] : slot.sideways ? [sidewaysM] : []
                        source: Qt.resolvedUrl(BarLayout.fileFor(slot.itemId))

                        Matrix4x4 { id: uprightM; matrix: rowClip.block.flipAbout(slot.rawW, slot.rawH) }
                        Matrix4x4 { id: sidewaysM; matrix: rowClip.block.mirrorAbout(slot.rawW, slot.rawH) }
                        opacity: slot.isOpener || (rowClip.block.layoutRef.flyHidden[slot.itemId] ?? false)
                            || BarLayout.placing[slot.itemId] === true ? 0 : 1
                        Behavior on opacity {
                            enabled: !BarLayout.placeLive
                            EffectsAnim { speed: "fast" }
                        }
                        onLoaded: {
                            item.host = rowClip.block
                            if ("itemId" in item)
                                item.itemId = slot.itemId
                            if ("arriveT" in item)
                                item.arriveT = Qt.binding(() => slot.growU)
                            if ("lingering" in item)
                                item.lingering = Qt.binding(() => slot.pc > 0.001 && !slot.ghost)
                        }
                    }
                }

                readonly property bool wantsExtras: slot.ghost || slot.isOpener || slot.selected
                onWantsExtrasChanged: Qt.callLater(slot.syncExtras)

                function syncExtras() {
                    if (!extras)
                        return
                    extras.active = slot.wantsExtras || (extras.item !== null && extras.item.leaving)
                }

                Loader {
                    id: extras
                    anchors.fill: parent
                    active: false
                    visible: active
                    sourceComponent: BarSlotExtras {
                        cell: slot
                        block: rowClip.block
                    }
                }
            }
        }
    }

    CustomText {
        id: dropHint
        anchors.centerIn: parent
        visible: rowClip.block.emptyInEdit
        opacity: rowClip.block.bodyFade
        transform: rowClip.block.vertical ? [dropFlip] : []

        Matrix4x4 { id: dropFlip; matrix: rowClip.block.mirrorAbout(dropHint.width, dropHint.height) }
        content: "Drop here"
        size: 11
        weight: 600
        customColor: Colors.outline
    }
}
