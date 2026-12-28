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
    x: -rowClip.overhang
    y: (rowClip.block.far ? -rowClip.block.lineUp : rowClip.block.lineUp) / 2
    width: rowClip.block.width + 2 * rowClip.overhang
    height: rowClip.block.barH
    clip: !rowClip.block.split

    Rectangle {
        x: 2 + rowClip.overhang
        y: 4
        width: Math.max(0, rowClip.block.width - 4)
        height: Math.max(0, rowClip.block.barH - 8)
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
        x: rowClip.block.pad + rowClip.overhang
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
                readonly property bool ghost: rowClip.block.editing && !slot.itemShown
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
                readonly property real rawW: slot.loaded ? loader.item.implicitWidth : 0
                readonly property real rawH: slot.loaded ? loader.item.implicitHeight : 0
                readonly property bool turns: slot.loaded && loader.item.rotatesWithBar === true
                readonly property bool upright: rowClip.block.vertical && slot.loaded && !slot.turns
                    && (loader.item.verticalReady === true || slot.rawW <= rowClip.block.barH - 4)
                readonly property bool sideways: rowClip.block.vertical && slot.loaded && !slot.turns && !slot.upright
                readonly property bool fullForm: rowClip.block.vertical && slot.loaded && loader.item.verticalReady !== true
                function noteFull() {
                    if (rowClip.block && slot.fullForm)
                        rowClip.block.noteFull(slot.itemId, slot.rawW)
                }
                onRawWChanged: if (slot.fullForm) Qt.callLater(slot.noteFull)
                onFullFormChanged: if (slot.fullForm) Qt.callLater(slot.noteFull)
                readonly property real contentWidth: slot.ghost ? 28 : (slot.upright ? slot.rawH : slot.rawW)
                readonly property real contentStart: slot.margin[0] + (slot.innerWidth - slot.contentWidth) / 2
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

                readonly property bool wanted: !slot.leaving && (slot.itemShown || rowClip.block.editing)
                property real presence: 0
                readonly property real pc: Math.max(0, slot.presence)
                Behavior on presence {
                    enabled: BarLayout.settled
                    SpatialAnim { speed: "fast" }
                }

                onPresenceChanged: if (slot.leaving && slot.presence <= 0.001) rowClip.block.slotGone(slot.itemId)
                Component.onCompleted: slot.presence = Qt.binding(() => slot.wanted ? 1 : 0)

                x: rowClip.block.slotLayout.xs[slot.index] ?? 0
                visible: slot.pc > 0.001
                width: (slot.innerWidth + slot.margin[0] + slot.margin[1]) * slot.pc
                height: rowClip.block.barH
                clip: slot.pc < 0.999
                readonly property bool dimmed: (rowClip.block.spotlitItem !== "" && !slot.selected) || rowClip.block.otherBlockSelected
                readonly property bool covered: rowClip.block.coveredAt(slot.x, slot.width)
                opacity: (slot.dragged || slot.covered ? 0 : Math.min(1, slot.pc))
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
                    x: slot.margin[0]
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
                    shown: slot.itemShown && rowClip.block.split
                    held: !!rowClip.block.pourHost && slot.loaded && loader.item.pourMeter === rowClip.block.pourHost
                }

                BarItemChip {
                    x: slot.margin[0]
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.innerWidth
                    height: rowClip.block.barH
                    itemId: slot.itemId
                    contentWidth: slot.contentWidth
                    contentHeight: slot.contentHeight
                    barH: rowClip.block.barH
                    turned: rowClip.block.vertical
                    shown: slot.itemShown && !rowClip.block.split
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

                Loader {
                    id: loader
                    x: Math.round(slot.contentStart + (slot.contentWidth - slot.rawW) / 2)
                    y: Math.round((rowClip.block.barH - slot.rawH) / 2)
                    transform: slot.upright ? [uprightM] : slot.sideways ? [sidewaysM] : []
                    source: Qt.resolvedUrl(BarLayout.fileFor(slot.itemId))

                    Matrix4x4 { id: uprightM; matrix: rowClip.block.flipAbout(slot.rawW, slot.rawH) }
                    Matrix4x4 { id: sidewaysM; matrix: rowClip.block.mirrorAbout(slot.rawW, slot.rawH) }
                    visible: slot.itemShown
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
                    }
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    visible: slot.ghost && slot.anchorPin && slot.revealT > 0.001
                    opacity: slot.revealT
                    x: slot.margin[0] + 1
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 13
                    color: slot.selected ? Colors.primary : Colors.primaryContainer
                }

                MaterialIconSymbol {
                    id: ghostIcon
                    visible: slot.ghost && slot.revealT > 0.001
                    opacity: (slot.anchorPin ? 1 : 0.6) * slot.revealT
                    x: slot.margin[0] + (28 - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    transform: rowClip.block.vertical ? [ghostFlip] : []

                    Matrix4x4 { id: ghostFlip; matrix: rowClip.block.flipAbout(ghostIcon.width, ghostIcon.height) }
                    content: slot.entry ? slot.entry.icon : ""
                    iconSize: slot.anchorPin ? 16 : 18
                    fill: slot.anchorPin ? 1 : 0
                    customColor: !slot.anchorPin ? Colors.outline
                        : slot.selected ? Colors.primaryText : Colors.primaryContainerText
                }

                Rectangle {
                    id: closeBadge
                    x: slot.margin[0] + (slot.innerWidth - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.isOpener ? 28 : 12
                    height: width
                    radius: width / 2
                    color: closeArea.containsMouse ? Colors.primary : Colors.primaryContainer
                    opacity: slot.isOpener ? 1 : 0
                    visible: closeBadge.opacity > 0.01
                    Behavior on opacity {
                        EffectsAnim { speed: "fast" }
                    }
                    Behavior on width {
                        SpatialAnim { speed: "fast" }
                    }
                    Behavior on color {
                        EffectsColorAnim { speed: "fast" }
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "close"
                        iconSize: slot.isOpener ? 16 : 7
                        Behavior on iconSize { SpatialAnim { speed: "fast" } }
                        customColor: closeArea.containsMouse ? Colors.primaryText : Colors.primaryContainerText
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        enabled: slot.isOpener
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rowClip.block.closePanel()
                    }

                    CustomToolTip { content: "Close"; visible: closeArea.containsMouse }
                }

                Rectangle {
                    id: selRing
                    visible: slot.selected
                    x: slot.margin[0] - 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.innerWidth + 6
                    height: Math.max(32, slot.chipHeight + 6)
                    radius: 10
                    color: "transparent"
                    border.width: 2
                    border.color: Colors.primary
                    property real settle: 1
                    scale: 1 + 0.22 * (1 - selRing.settle)
                    onVisibleChanged: if (selRing.visible) ringSettle.restart()

                    NumberAnimation {
                        id: ringSettle
                        target: selRing
                        property: "settle"
                        from: 0
                        to: 1
                        duration: 340
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.4
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -4
                        radius: selRing.radius + 4
                        color: "transparent"
                        border.width: 3
                        border.color: Qt.alpha(Colors.primary, 0.22)
                    }
                }
            }
        }
    }

    CustomText {
        id: dropHint
        anchors.centerIn: parent
        visible: rowClip.block.emptyInEdit
        transform: rowClip.block.vertical ? [dropFlip] : []

        Matrix4x4 { id: dropFlip; matrix: rowClip.block.mirrorAbout(dropHint.width, dropHint.height) }
        content: "Drop here"
        size: 11
        weight: 600
        customColor: Colors.outline
    }
}
