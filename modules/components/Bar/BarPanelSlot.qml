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

Loader {
    id: slot

    required property Item block
    required property Item host
    required property Item box
    required property Item panelSet

    property string kind: ""
    property bool shown: false
    property real usedAt: 0
    property real closedAt: 0
    property real homeX: 0
    readonly property real clipX: slot.host.x + slot.box.x
    readonly property real clipY: slot.host.y + slot.box.areaY
    readonly property real clipShift: slot.box.y - slot.box.areaY
    readonly property real fw: slot.block.vertical ? slot.height : slot.width
    readonly property real fh: slot.block.vertical ? slot.width : slot.height
    readonly property real slideY: slot.block.far ? Math.max(0, slot.box.areaH - slot.fh)
                                                : Math.min(0, slot.box.areaH - slot.fh)
    readonly property real pinY: slot.block.far ? slot.box.areaH - slot.fh - slot.block.tuckShown : slot.block.tuckShown
    property real reveal: 1
    property real drift: 0
    property bool quiet: false
    property bool ride: false
    property bool stay: false
    property real swapIn: 1
    property real swapShift: 0

    ParallelAnimation {
        id: swapFx
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.swap.delay }
            NumberAnimation { target: slot; property: "swapIn"; to: 1; duration: M3Motion.swap.fadeDuration; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.swap.delay }
            NumberAnimation {
                target: slot; property: "swapShift"; to: 0; duration: M3Motion.swap.slideDuration
                easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.swap.inCurve
            }
        }
    }

    NumberAnimation {
        id: swapOutFx
        target: slot
        property: "swapShift"
        duration: M3Motion.swap.outDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: M3Motion.swap.outCurve
    }
    readonly property bool morphKeep: slot.block.morphHold && slot.kind === slot.block.heroKind
    readonly property real rideY: slot.block.far ? Math.max(0, slot.pinY) : Math.min(slot.pinY, slot.box.areaH - slot.fh)

    property bool fresh: false

    function refresh() {
        if (!slot.shown || swapFx.running || !slot.block.sharedMotion)
            return
        freshAnim.stop()
        slot.fresh = true
        freshAnim.start()
    }

    NumberAnimation {
        id: freshAnim
        target: slot
        property: "swapIn"
        from: 0
        to: 1
        duration: M3Motion.swap.fadeDuration
        easing.type: Easing.OutCubic
        onStopped: slot.fresh = false
    }

    function enter() {
        if (!slot.shown)
            return
        if (slot.quiet) {
            revealAnim.stop()
            slot.reveal = 1
            slot.drift = 0
            return
        }
        if (slot.status !== Loader.Ready) {
            revealAnim.stop()
            slot.reveal = 0
            slot.drift = 14
            return
        }
        slot.reveal = 0
        slot.drift = 14
        revealAnim.restart()
    }

    onLoaded: slot.enter()

    ParallelAnimation {
        id: revealAnim
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.scaled(40) }
            NumberAnimation {
                target: slot; property: "reveal"; to: 1
                duration: M3Motion.scaled(480)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: M3Motion.scaled(30) }
            NumberAnimation {
                target: slot; property: "drift"; to: 0
                duration: M3Motion.scaled(520)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
            }
        }
    }

    layer.enabled: slot.reveal < 1 && slot.visible
    layer.smooth: true
    layer.effect: GE.OpacityMask { maskSource: wipe }

    Item {
        id: wipe
        visible: false
        width: slot.width
        height: slot.height

        Rectangle {
            id: wipeEdge
            readonly property real feather: 48
            readonly property real span: wipe.height + feather
            width: wipe.width
            height: span
            y: slot.block.far ? (1 - slot.reveal) * span - feather : (slot.reveal - 1) * span
            gradient: Gradient {
                GradientStop { position: 0; color: slot.block.far ? "transparent" : "white" }
                GradientStop { position: slot.block.far ? wipeEdge.feather / wipeEdge.span : 1 - wipeEdge.feather / wipeEdge.span; color: "white" }
                GradientStop { position: 1; color: slot.block.far ? "white" : "transparent" }
            }
        }
    }
    transform: slot.block.vertical ? (slot.box.morphing ? [slotFlip, slotMorph] : [slotFlip]) : slot.box.morphing ? [slotMorph] : []

    Matrix4x4 { id: slotFlip; matrix: Qt.matrix4x4(0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    Matrix4x4 {
        id: slotMorph
        readonly property point shift: slot.box.morphShift(slot.x, slot.y)
        matrix: slot.block.morphRide
            ? Qt.matrix4x4(1, 0, 0, slot.block.rideDx, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            : Qt.matrix4x4(slot.box.morphS, 0, 0, slotMorph.shift.x, 0, slot.box.morphS, 0, slotMorph.shift.y, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    onShownChanged: {
        freshAnim.stop()
        if (slot.shown) {
            slotCache.stop()
            slot.quiet = slot.block.panelSwap || slot.block.caeStyle || slot.block.morphFloat || slot.block.growLive
            slot.ride = slot.block.caeStyle && !slot.block.panelSwap && !slot.block.growLive
            slot.stay = false
            slot.homeX = Qt.binding(() => slot.block.growStill ? slot.block.heldX + (slot.block.heldW - slot.fw) / 2
                                                               : slot.block.tabX + (slot.block.tabW - slot.fw) / 2)
            swapFx.stop()
            swapOutFx.stop()
            if (slot.block.swapSlide) {
                slot.swapIn = 0
                slot.swapShift = slot.block.swapDir * M3Motion.swap.shift
                swapFx.start()
            } else {
                slot.swapIn = 1
                slot.swapShift = 0
            }
            slot.enter()
        } else {
            swapFx.stop()
            if (slot.block.swapSlide && slot.block.shownKind !== "") {
                swapOutFx.to = -slot.block.swapDir * M3Motion.swap.shift
                swapOutFx.start()
            }
            slot.closedAt = Date.now()
            slotCache.restart()
            slot.stay = slot.block.growLive && slot.block.shownKind === ""
            slot.ride = slot.block.caeStyle && slot.block.shownKind === "" && !slot.stay
            slot.homeX = slot.homeX
        }
    }

    width: slot.block.kindWidth(slot.kind)
    height: slot.block.contentHeight(slot.kind)

    x: Math.round(slot.block.absX + slot.homeX + slot.swapShift) - slot.block.absX - slot.clipX
    y: Math.round(slot.clipY + (slot.ride ? slot.rideY
        : slot.shown || slot.morphKeep || slot.stay ? slot.pinY + (slot.block.far ? 1 : -1) * (slot.drift + slot.block.contentDrift)
        : slot.slideY)) - slot.clipY - slot.clipShift
    active: slot.kind !== ""
    opacity: slot.shown ? slot.swapIn : slot.morphKeep ? 1 : 0
    visible: slot.opacity > 0.01
    z: slot.shown ? 1 : 0


    Timer {
        id: slotCache
        interval: 30000
        onTriggered: {
            if (slot.shown || slot.block.keepsWarm(slot.kind))
                return
            if (slot.kind === slot.block.residentKind && Date.now() - slot.closedAt < 180000) {
                slotCache.restart()
                return
            }
            if (slot.block.familyShown && slot.block.familyKinds.indexOf(slot.kind) >= 0) {
                slotCache.restart()
                return
            }
            slot.kind = ""
        }
    }

    Behavior on opacity {
        enabled: (slot.opacity > 0.5 || slot.block.caeStyle) && !swapFx.running && !slot.fresh
        EffectsAnim { speed: slot.block.swapSlide ? "fast" : "default" }
    }

    sourceComponent: slot.panelSet.forKind(slot.kind)
}
