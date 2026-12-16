import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool iconSizable: true
    readonly property real box: BarLayout.boxFor(root.itemId, root.host)
    readonly property real iconPx: BarLayout.iconPxFor(root.itemId, root.box, 18)
    readonly property real plate: BarLayout.platePxFor(root.box, root.iconPx, 18, 26)
    readonly property color plateColor: hov.containsMouse ? Colors.primaryContainer : Qt.alpha(Colors.primaryContainer, 0)
    readonly property bool plateless: BarLayout.chipHovers(root.itemId, root.implicitWidth, root.implicitHeight)
    readonly property bool plateOn: root.plateColor.a > 0.01
    readonly property real labelPx: BarLayout.scaleFor(root.iconPx, 18, 13, 8)
    readonly property real gapPx: BarLayout.scaleFor(root.iconPx, 18, 6, 3)
    readonly property real padPx: root.plate - root.iconPx
    readonly property bool showPercent: BarLayout.opt(root.itemId, "showPercent") !== false
    readonly property string style: {
        const s = BarLayout.opt(root.itemId, "style") ?? "icon"
        return s === "sweep" ? "cookie" : s
    }
    readonly property bool cookie: root.style === "cookie" || root.style === "fill"
    readonly property bool ring: root.style === "ring"
    readonly property bool capsule: root.style === "capsule"
    readonly property bool level2: root.ring || root.capsule
    readonly property bool meter: root.cookie || root.level2
    readonly property bool filled: root.style === "fill" || BarLayout.opt(root.itemId, "meter") === "fill"
    readonly property bool bigCookie: root.cookie && !!root.host && root.host.split === true
    readonly property string shapeName: BarLayout.opt(root.itemId, "shape") ?? "sunny"
    readonly property string plateShape: root.bigCookie ? root.shapeName : ""
    readonly property real plateInset: root.bigCookie && !root.filled ? sunCookie.ring : 0
    readonly property bool hoverPlate: !root.meter
    property bool armed: false
    property real sunAngle: 0
    property real lastLevel: -1
    onLevelChanged: {
        if (root.armed && root.lastLevel >= 0 && root.level !== root.lastLevel) {
            root.sunAngle += (root.level - root.lastLevel) * 180
            sunSettle.restart()
        }
        root.lastLevel = root.level
    }
    Timer {
        id: sunSettle
        interval: 700
        onTriggered: root.sunAngle = Math.round(root.sunAngle / 90) * 90
    }
    Timer {
        interval: 1500
        running: true
        onTriggered: root.armed = true
    }
    readonly property color plateTone: root.bigCookie ? (root.host.plateFill ?? Colors.surface) : Colors.surface

    readonly property var monitor: ServiceBrightness.getMonitorForScreen(layout.screen)
    readonly property real realLevel: root.monitor?.brightness ?? 0
    readonly property string pv: BarLayout.previewOf(root.itemId)
    readonly property real level: root.pv === "low" ? 0.1 : root.pv === "full" ? 1 : root.realLevel
    readonly property real step: Math.max(1, Math.min(10, BarLayout.opt(root.itemId, "scrollStep") ?? 5)) / 100
    readonly property bool shown: !!root.monitor
    readonly property bool onSide: !!root.host && root.host.vertical === true
    readonly property bool sideCompact: root.onSide && (!root.host.compactFor || root.host.compactFor(root.itemId))
    readonly property bool vertical: root.onSide
    readonly property bool sideNum: root.vertical && !root.sideCompact && root.showPercent && !root.meter
    readonly property bool verticalReady: root.vertical

    implicitWidth: pill.width
    implicitHeight: pill.height

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: root.bigCookie ? root.host.barH
            : root.level2 ? Math.max(root.plate, row.implicitWidth)
            : root.vertical ? Math.max(root.plate, row.implicitWidth + 8)
            : root.showPercent && !root.meter ? row.implicitWidth + root.padPx : root.plate
        height: root.bigCookie ? root.host.barH
            : root.level2 ? Math.max(root.plate, row.implicitHeight)
            : root.sideNum ? row.implicitHeight + 8 : root.plate
        radius: Math.min(width, height) / 2
        color: root.plateless || root.meter ? Qt.alpha(root.plateColor, 0) : root.plateColor
        Behavior on color { ColorAnimation { duration: 150 } }

        GridLayout {
            id: row
            anchors.centerIn: parent
            columns: root.vertical ? 1 : -1
            rowSpacing: 1
            columnSpacing: root.gapPx

            BarShapeMeter {
                id: sunCookie
                Layout.alignment: Qt.AlignHCenter
                visible: root.cookie
                Layout.preferredWidth: root.bigCookie ? BarLayout.plateH(root.itemId, root.host.barH) : Math.round(root.iconPx * 1.45)
                Layout.preferredHeight: Layout.preferredWidth
                value: root.level
                shape: root.shapeName
                thickness: BarLayout.opt(root.itemId, "thickness") ?? -1
                filled: root.filled
                iconFit: root.filled ? 1 : 0.88
                tone: BarLayout.roleColor(BarLayout.opt(root.itemId, "color") ?? "primary")
                onTone: BarLayout.onRoleColor(BarLayout.opt(root.itemId, "color") ?? "primary")
                angle: BarLayout.itemStyle(root.itemId, "rotate", 0)
                icon: root.level > 0.66 ? "brightness_high" : root.level > 0.33 ? "brightness_medium" : "brightness_low"
                iconAngle: root.sunAngle
                spins: true
                iconSize: BarLayout.itemStyle(root.itemId, "iconSize", 0)
                track: root.bigCookie ? "transparent" : Colors.surfaceContainerHighest
                ground: root.plateTone
                onPlate: root.bigCookie
            }

            BarLevelMeter {
                Layout.alignment: Qt.AlignHCenter
                visible: root.level2
                mode: root.capsule ? "capsule" : "ring"
                upright: root.vertical
                iconPx: root.iconPx
                numberInside: BarLayout.opt(root.itemId, "ringNumber") === true
                size: BarLayout.opt(root.itemId, "capsuleSize") ?? "regular"
                value: root.level
                icon: root.level > 0.66 ? "brightness_7" : root.level > 0.33 ? "brightness_6" : "brightness_5"
                label: Math.round(root.level * 100) + ""
                tone: BarLayout.roleColor(BarLayout.opt(root.itemId, "color") ?? "primary")
                onTone: BarLayout.onRoleColor(BarLayout.opt(root.itemId, "color") ?? "primary")
            }

            HeroTag { key: "heading"; item: sunIcon.visible ? sunIcon : sunCookie; owner: root }
            HeroTag { key: sunText.visible ? "percent" : "-"; item: sunText; owner: root }
            MaterialIconSymbol {
                id: sunIcon
                Layout.alignment: Qt.AlignHCenter
                visible: !root.meter
                content: sunText.visible || root.sideNum ? "brightness_7" : root.level > 0.66 ? "brightness_7" : root.level > 0.33 ? "brightness_6" : "brightness_5"
                iconSize: root.iconPx
                customColor: hov.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
                Behavior on customColor { ColorAnimation { duration: 150 } }
            }

            CustomText {
                id: sunText
                visible: root.showPercent && !root.vertical && !root.meter
                Layout.alignment: Qt.AlignHCenter
                content: Math.round(root.level * 100) + (root.vertical ? "" : "%")
                size: root.vertical ? root.labelPx - 2 : root.labelPx
                weight: 700
                customColor: hov.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
                Behavior on customColor { ColorAnimation { duration: 150 } }
            }

            BarSideNumber {
                visible: root.sideNum
                Layout.alignment: Qt.AlignHCenter
                value: Math.round(root.level * 100) + ""
                maxWidth: (root.host ? root.host.barH : 40) - 10
                ink: hov.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
                size: root.labelPx - 1
            }
        }

        MouseArea {
            id: hov
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.host) root.host.openPanel("brightness", root)
            onWheel: wheel => {
                const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                if (!root.monitor || !root.monitor.ready || d === 0)
                    return
                root.monitor.setBrightness(Math.max(0.01, Math.min(1, root.realLevel + (d > 0 ? root.step : -root.step))))
            }
        }
    }
}
