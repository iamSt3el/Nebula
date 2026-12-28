import QtQuick
import Quickshell.Services.UPower
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true
    readonly property bool iconSizable: true
    readonly property real box: BarLayout.boxFor(root.itemId, root.host)
    readonly property real iconPx: BarLayout.iconPxFor(root.itemId, root.box, 18)
    readonly property real plate: BarLayout.platePxFor(root.box, root.iconPx, 18, 28)
    readonly property color plateColor: hov.containsMouse ? Colors.primaryContainer
         : root.low ? Qt.alpha(Colors.error, 0.15) : Qt.alpha(Colors.primaryContainer, 0)
    readonly property bool plateless: BarLayout.chipHovers(root.itemId, root.implicitWidth,
                                                           root.implicitHeight)
    readonly property bool plateOn: root.plateColor.a > 0.01
    readonly property real labelPx: BarLayout.scaleFor(root.iconPx, 18, 13, 8)
    readonly property real gapPx: BarLayout.scaleFor(root.iconPx, 18, 4, 2)
    readonly property real padPx: root.plate - root.iconPx
    readonly property bool low: root.pLevel < 0.2 && !root.pCharging
    readonly property string style: BarLayout.opt(root.itemId, "style") ?? "solid"
    readonly property string pv: BarLayout.previewOf(root.itemId)
    readonly property real pLevel: root.pv === "critical" ? 0.08 : root.pv === "low" ? 0.18 : root.pv === "full" ? 1
        : root.pv === "charging" ? 0.6 : ServiceUPower.powerLevel
    readonly property bool pCharging: root.pv === "charging" || (root.pv === "" && ServiceUPower.isCharging)
    readonly property bool showPercent: BarLayout.opt(root.itemId, "showPercent") === true && root.style !== "number"
    readonly property real glyphSize: {
        const s = Math.round(root.iconPx * 20 / 18)
        return root.onSide && root.host ? Math.min(s, Math.floor((root.host.barH - 6) * 20 / 30)) : s
    }
    readonly property bool onSide: !!root.host && root.host.vertical === true
    readonly property bool sideCompact: root.onSide && (!root.host.compactFor || root.host.compactFor(root.itemId))
    readonly property bool vertical: root.onSide
    readonly property bool sideNum: root.vertical && !root.sideCompact && root.showPercent
    readonly property bool verticalReady: root.vertical
    readonly property bool critical: root.pLevel > 0 && root.pLevel <= 0.15 && !root.pCharging

    onCriticalChanged: if (!root.critical) root.opacity = 1

    SequentialAnimation on opacity {
        running: root.critical
        loops: Animation.Infinite
        NumberAnimation { to: 0.4; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
    }
    readonly property color ink: hov.containsMouse ? Colors.primaryContainerText
                               : root.low ? Colors.error : Colors.surfaceText

    implicitWidth: root.vertical ? Math.max(root.plate, battRow.implicitWidth + 8)
        : root.showPercent || glyphItem.implicitWidth > root.plate - 8 ? battRow.implicitWidth + root.padPx : root.plate
    implicitHeight: root.sideNum ? battRow.implicitHeight + 8 : root.plate
    radius: Math.min(width, height) / 2
    color: root.plateless ? Qt.alpha(root.plateColor, 0) : root.plateColor
    Behavior on color { ColorAnimation { duration: 150 } }

    Grid {
        id: battRow
        anchors.centerIn: parent
        spacing: root.vertical ? 1 : root.gapPx
        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        BatteryGlyph {
            id: glyphItem
            kind: root.style
            size: root.glyphSize
            level: root.pLevel
            charging: root.pCharging
            plugged: root.pv !== "" ? root.pv === "full"
                : !root.pCharging && !UPower.onBattery && UPower.displayDevice.isPresent
            saver: root.pv === "" && ServiceUPower.powerProfile === 0
            missing: root.pv === "" && !UPower.displayDevice.isPresent
            mono: hov.containsMouse
            ink: hov.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
            ground: root.plateOn ? Qt.tint(Colors.surface, root.plateColor) : Colors.surface
        }

        CustomText {
            visible: root.showPercent && !root.vertical
            content: Math.round(root.pLevel * 100) + (root.vertical ? "" : "%")
            size: root.vertical ? root.labelPx - 2 : root.labelPx
            weight: 700
            customColor: root.ink
        }

        BarSideNumber {
            visible: root.sideNum
            value: Math.round(root.pLevel * 100) + ""
            maxWidth: (root.host ? root.host.barH : 40) - 10
            ink: root.ink
            size: root.labelPx - 1
        }
    }

    HeroTag { key: "battery"; item: battRow; owner: root }

    MouseArea {
        id: hov
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.host) root.host.openPanel("battery", root)
    }

    CustomToolTip {
        content: (root.pCharging ? "Charging · " : "")
               + Math.round(root.pLevel * 100) + "%"
        detail: root.pCharging && ServiceUPower.timeToFull !== "0m" ? "Full in " + ServiceUPower.timeToFull : ""
        visible: hov.containsMouse && !(root.host && root.host.panelKind === "battery")
    }
}
