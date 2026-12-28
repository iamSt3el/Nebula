import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true
    readonly property bool iconSizable: true
    readonly property real box: BarLayout.boxFor(root.itemId, root.host)
    readonly property real iconPx: BarLayout.iconPxFor(root.itemId, root.box, 18)
    readonly property real plate: BarLayout.platePxFor(root.box, root.iconPx, 18, 26)
    readonly property color plateColor: volHov.containsMouse ? Colors.primaryContainer : Qt.alpha(Colors.primaryContainer, 0)
    readonly property bool plateless: BarLayout.chipHovers(root.itemId, root.implicitWidth,
                                                           root.implicitHeight)
    readonly property bool plateOn: root.plateColor.a > 0.01
    readonly property real labelPx: BarLayout.scaleFor(root.iconPx, 18, 13, 8)
    readonly property real gapPx: BarLayout.scaleFor(root.iconPx, 18, 6, 3)
    readonly property real padPx: root.plate - root.iconPx
    readonly property string style: BarLayout.opt(root.itemId, "style") ?? "waves"
    readonly property bool filled: root.style === "fill"
    readonly property bool showPercent: !root.filled && BarLayout.opt(root.itemId, "showPercent") !== false
    readonly property bool bigFill: root.filled && !!root.host && root.host.split === true
    readonly property string shapeName: BarLayout.opt(root.itemId, "shape") ?? "cookie9"
    readonly property string plateShape: root.bigFill ? root.shapeName : ""
    readonly property Item pourMeter: root.bigFill ? volFill : null
    readonly property bool hoverPlate: !root.filled
    readonly property color plateTone: root.bigFill ? (root.host.plateFill ?? Colors.surface) : Colors.surface
    readonly property string toneRole: BarLayout.opt(root.itemId, "color") ?? "primary"
    readonly property color ink: volHov.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
    readonly property string pv: BarLayout.previewOf(root.itemId)
    readonly property bool muted: root.pv === "muted" || (root.pv === "" && ServicePipewire.muted)
    readonly property real vol: root.pv === "low" ? 0.1 : root.pv === "full" ? 1 : ServicePipewire.volume
    readonly property real step: Math.max(1, Math.min(10, BarLayout.opt(root.itemId, "scrollStep") ?? 5)) / 100
    readonly property bool headphones: {
        const s = ServicePipewire.sink
        const t = ((s?.description ?? "") + " " + (s?.name ?? "") + " " + (s?.nickname ?? "")).toLowerCase()
        return /headphone|headset|earbud|buds|airpods|bluez/.test(t)
    }
    readonly property bool onSide: !!root.host && root.host.vertical === true
    readonly property bool sideCompact: root.onSide && (!root.host.compactFor || root.host.compactFor(root.itemId))
    readonly property bool vertical: root.onSide
    readonly property bool sideNum: root.vertical && !root.sideCompact && root.showPercent && !root.muted
    readonly property bool verticalReady: root.vertical

    implicitWidth: volPill.width
    implicitHeight: volPill.height

    Rectangle {
        id: volPill
        anchors.verticalCenter: parent.verticalCenter
        width: root.bigFill ? root.host.barH
            : root.vertical ? Math.max(root.plate, volRow.implicitWidth + 8)
            : root.showPercent ? volRow.implicitWidth + root.padPx : Math.max(root.plate, volRow.implicitWidth)
        height: root.bigFill ? root.host.barH
            : root.sideNum ? volRow.implicitHeight + 8 : root.plate
        radius: Math.min(width, height) / 2
        color: root.plateless || root.filled ? Qt.alpha(root.plateColor, 0) : root.plateColor
        Behavior on color { ColorAnimation { duration: 150 } }

        HeroTag { key: "volume"; item: root.filled ? volFill : volGlyph; owner: root }
        HeroTag { key: volText.visible ? "percent" : "-"; item: volText; owner: root }

        GridLayout {
            id: volRow
            anchors.centerIn: parent
            columns: root.vertical ? 1 : -1
            rowSpacing: 1
            columnSpacing: root.gapPx

            BarShapeMeter {
                id: volFill
                Layout.alignment: Qt.AlignHCenter
                visible: root.filled
                Layout.preferredWidth: root.bigFill ? BarLayout.plateH(root.itemId, root.host.barH) : Math.round(root.iconPx * 1.45)
                Layout.preferredHeight: Layout.preferredWidth
                filled: true
                bare: !!root.host && root.host.pourHost === volFill
                shape: root.shapeName
                angle: BarLayout.itemStyle(root.itemId, "rotate", 0)
                iconSize: BarLayout.itemStyle(root.itemId, "iconSize", 0)
                tone: BarLayout.roleColor(root.toneRole)
                onTone: BarLayout.onRoleColor(root.toneRole)
                track: root.bigFill ? "transparent" : Colors.surfaceContainerHighest
                ground: root.plateTone
                onPlate: root.bigFill
                value: root.muted ? 0 : root.vol
                icon: root.muted ? "volume_off" : root.headphones ? "headphones" : "volume_up"
            }

            LevelGlyph {
                visible: !root.filled
                id: volGlyph
                Layout.alignment: Qt.AlignHCenter
                kind: root.style
                size: Math.round(root.iconPx * 20 / 18)
                level: root.vol
                muted: root.muted
                headphones: root.headphones
                ink: root.ink
                ground: root.plateOn ? Qt.tint(Colors.surface, root.plateColor) : Colors.surface
            }

            CustomText {
                id: volText
                visible: root.showPercent && !root.vertical
                Layout.alignment: Qt.AlignHCenter
                content: root.muted ? "Muted"
                       : Math.round(root.vol * 100) + (root.vertical ? "" : "%")
                size: root.vertical ? root.labelPx - 2 : root.labelPx; weight: 700
                customColor: root.ink
                Behavior on customColor { ColorAnimation { duration: 150 } }
            }

            BarSideNumber {
                visible: root.sideNum
                Layout.alignment: Qt.AlignHCenter
                value: Math.round(root.vol * 100) + ""
                maxWidth: (root.host ? root.host.barH : 40) - 10
                ink: root.ink
                size: root.labelPx - 1
            }
        }

        MouseArea {
            id: volHov
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    ServicePipewire.toggleMute()
                else if (root.host)
                    root.host.openPanel("sound", root)
            }
            onWheel: wheel => {
                const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                if (d > 0)
                    ServicePipewire.incrementVolume(root.step)
                else if (d < 0)
                    ServicePipewire.decrementVolume(root.step)
            }
        }
    }
}
