import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property Item host: null
    property string itemId: ""
    property bool shown: true
    property bool alert: false

    property string icon: ""
    property bool active: false
    property bool on: root.active
    property bool clickable: true
    property string label: ""
    property string sub: ""
    property string tip: ""
    property string detail: ""
    property bool tipHidden: false
    property Component glyph: null

    signal activated()

    readonly property bool showLabel: BarLayout.opt(root.itemId, "showLabel") === true
    readonly property bool tile: BarLayout.opt(root.itemId, "look") === "tile"
    readonly property bool lit: root.on || root.alert
    readonly property bool hovered: root.clickable && hov.containsMouse
    readonly property color ink: root.tile
        ? (root.alert ? Colors.errorContainerText : root.lit ? Colors.primaryText
           : root.hovered ? Colors.primaryContainerText : Colors.surfaceText)
        : root.hovered ? Colors.primaryContainerText
        : root.alert ? Colors.error
        : root.active ? Colors.primary : Colors.surfaceText
    readonly property bool iconSizable: true
    readonly property real hostIcon: root.host && root.host.iconSize ? root.host.iconSize : 0
    property real defaultIcon: root.hostIcon > 0 ? Math.round(root.hostIcon * 0.69) : 18
    property real defaultPlate: root.hostIcon > 0 ? root.hostIcon + 8 : 28
    readonly property real box: BarLayout.boxFor(root.itemId, root.host)
    readonly property real iconPx: BarLayout.iconPxFor(root.itemId, root.box, root.defaultIcon)
    readonly property real plate: BarLayout.platePxFor(root.box, root.iconPx,
                                                       root.defaultIcon, root.defaultPlate)
    readonly property real tileSide: {
        const room = root.host && root.host.barH > 0 ? root.host.barH - 8 : root.plate + 8
        return Math.round(Math.max(root.plate, Math.min(root.plate + 8, room)))
    }
    readonly property color plateColor: root.tile
        ? (root.alert ? Colors.errorContainer
           : root.lit ? (root.hovered ? Qt.tint(Colors.primary, Qt.alpha(Colors.primaryText, 0.1)) : Colors.primary)
           : root.hovered ? Colors.primaryContainer : Colors.surfaceContainerHighest)
        : root.hovered ? Colors.primaryContainer
        : root.alert ? Qt.alpha(Colors.error, 0.16)
        : root.active ? Qt.alpha(Colors.primary, 0.18) : Qt.alpha(Colors.primaryContainer, 0)
    readonly property bool plateless: !root.tile && BarLayout.chipHovers(root.itemId, root.implicitWidth,
                                                                        root.implicitHeight)
    readonly property bool plateOn: root.plateColor.a > 0.01
    readonly property bool hoverPlate: !root.tile
    readonly property real labelPx: BarLayout.scaleFor(root.iconPx, root.defaultIcon, 12, 8)
    readonly property real gapPx: BarLayout.scaleFor(root.iconPx, root.defaultIcon, root.tile ? 8 : 6, 3)
    readonly property real padPx: BarLayout.scaleFor(root.iconPx, root.defaultIcon, root.tile ? 26 : 18, 8)
    readonly property real side: root.tile ? root.tileSide : root.plate

    implicitWidth: root.showLabel ? row.implicitWidth + root.padPx : root.side
    implicitHeight: root.side
    radius: root.tile && !root.lit ? Math.round(root.side * 0.32) : root.side / 2
    color: root.plateless ? Qt.alpha(root.plateColor, 0) : root.plateColor
    Behavior on color { EffectsColorAnim {} }
    Behavior on radius { SpatialAnim { speed: "fast" } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.gapPx

        Loader {
            id: glyphLoader
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: root.glyph ?? symbolComp
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showLabel

            CustomText {
                content: root.label
                size: root.labelPx
                weight: 700
                customColor: root.ink
            }

            CustomText {
                visible: root.tile && root.sub !== ""
                content: root.sub
                size: Math.max(8, root.labelPx - 2)
                weight: 500
                opacity: 0.8
                customColor: root.ink
            }
        }
    }

    Component {
        id: symbolComp
        MaterialIconSymbol {
            content: root.icon
            iconSize: root.iconPx
            fill: root.tile && root.lit ? 1 : 0
            customColor: root.ink
        }
    }

    HeroTag { key: "heading"; item: glyphLoader; owner: root }

    MouseArea {
        id: hov
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.clickable) root.activated()
    }

    CustomToolTip {
        content: root.tip !== "" ? root.tip : root.label
        detail: root.detail
        visible: hov.containsMouse && !root.showLabel && !root.tipHidden
    }
}
