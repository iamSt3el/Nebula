pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs.modules.utils
import qs.modules.customComponents
import qs.modules.services
import qs.modules.settings
import "../../MatrialShapes/" as MaterialShapes

Item {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property var cell: UPower.devices.values.find(d => d && d.isLaptopBattery) ?? UPower.displayDevice
    readonly property real rate: Math.abs(root.cell.changeRate)
    readonly property real level: Math.max(0, Math.min(1, root.dev.percentage))
    readonly property int state: root.dev.state
    readonly property bool charging: root.state === UPowerDeviceState.Charging
    readonly property bool full: root.state === UPowerDeviceState.FullyCharged
    readonly property bool plugged: !UPower.onBattery
    readonly property bool low: root.level < 0.2 && !root.plugged
    readonly property bool saver: ServiceUPower.powerProfile === 0
    readonly property color tint: root.low ? Colors.error : root.plugged ? Colors.primary
        : root.saver ? Colors.tertiary : Colors.secondary
    readonly property color onTint: root.low ? Colors.errorText : root.plugged ? Colors.primaryText
        : root.saver ? Colors.tertiaryText : Colors.secondaryText

    readonly property real secondsLeft: root.cell.timeToEmpty > 0 ? root.cell.timeToEmpty
        : root.rate > 0 ? root.cell.energy / root.rate * 3600 : 0

    readonly property real hoursToFull: root.cell.timeToFull > 0 ? root.cell.timeToFull / 3600
        : root.rate > 0.05 ? Math.max(0, root.cell.energyCapacity - root.cell.energy) / root.rate : 0
    readonly property real hours: root.charging ? root.hoursToFull : root.plugged ? 0 : root.secondsLeft / 3600
    readonly property bool known: root.hours > 0
    readonly property date endsAt: new Date(clock.date.getTime() + root.hours * 3600000)
    readonly property var endParts: Qt.formatDateTime(root.endsAt, "h:mm ap").split(" ")
    readonly property real nowAngle: ((clock.date.getHours() % 12) * 60 + clock.date.getMinutes()) / 720 * 360 - 90
    readonly property real spanTarget: root.plugged && !root.charging ? 360 : Math.min(360, root.hours / 12 * 360)
    readonly property int moved: Math.max(0, Math.round((root.cell.percentage - ServiceUPower.logStartLevel) * (root.plugged ? 100 : -100)))
    readonly property bool logged: ServiceUPower.logValues.length > 0

    readonly property string chipLabel: root.charging ? "Charging" : root.full ? "Full"
        : root.plugged ? "Plugged in" : root.low ? "Low battery" : "On battery"
    readonly property string chipIcon: root.charging ? "bolt" : root.plugged ? "power"
        : root.low ? "battery_alert" : "battery_" + Math.max(0, Math.min(6, Math.round(root.level * 6))) + "_bar"

    readonly property var heroFacts: {
        const out = []
        if (root.rate > 0.05)
            out.push({ v: root.rate.toFixed(1) + " W", k: root.charging ? "going in" : "drawing" })
        else
            out.push({ v: "0 W", k: root.plugged ? "not charging" : "drawing" })
        if (root.plugged && !root.charging) {
            if (ServiceUPower.logLast > 0)
                out.push({ v: root.clockOf(new Date(ServiceUPower.logLast)), k: "full since" })
            else if (ServiceUPower.health > 0)
                out.push({ v: Math.round(ServiceUPower.health * 100) + "%", k: "health" })
        } else if (ServiceUPower.logSince > 0) {
            out.push({ v: root.moved + "%", k: (root.plugged ? "gained since " : "used since ") + root.clockOf(new Date(ServiceUPower.logSince)) })
        }
        return out
    }

    readonly property var logFacts: [
        { k: root.plugged ? "Gained" : "Used", v: root.moved + "%" },
        { k: "Average", v: ServiceUPower.logAverage.toFixed(1) + " W" },
        { k: "Peak", v: ServiceUPower.logPeak.toFixed(1) + " W" },
        { k: "Lowest", v: ServiceUPower.logLowest.toFixed(1) + " W" }
    ]

    function clockOf(d) {
        return Qt.formatDateTime(d, "h:mm ap")
    }

    function span(ms) {
        const m = Math.max(0, Math.round(ms / 60000))
        return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m + " min"
    }

    function modeDetail(id) {
        if (root.plugged)
            return ""
        if (ServiceUPower.powerProfile === id)
            return root.secondsLeft > 0 ? root.duration(root.secondsLeft) : ""
        const w = ServiceUPower.profileWatts(id)
        return w > 0 ? root.duration(root.cell.energy / w * 3600) : ""
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    function iconFor(d) {
        switch (d.type) {
        case UPowerDeviceType.Keyboard: return "keyboard"
        case UPowerDeviceType.Mouse: return "mouse"
        case UPowerDeviceType.Headset:
        case UPowerDeviceType.Headphones: return "headphones"
        case UPowerDeviceType.Phone: return "smartphone"
        case UPowerDeviceType.Tablet: return "tablet"
        case UPowerDeviceType.GamingInput: return "sports_esports"
        case UPowerDeviceType.Speakers: return "speaker"
        case UPowerDeviceType.Pen: return "stylus"
        case UPowerDeviceType.Touchpad: return "touchpad_mouse"
        }
        return "battery_full"
    }

    readonly property var devices: UPower.devices.values.filter(d => d && !d.isLaptopBattery
        && d.type !== UPowerDeviceType.LinePower && d.isPresent !== false && d.percentage > 0)

    function nameOf(d) {
        return d.model || UPowerDeviceType.toString(d.type)
    }

    function kindOf(d) {
        switch (d.type) {
        case UPowerDeviceType.GamingInput: return "Controller"
        case UPowerDeviceType.Headphones: return "Headphones"
        case UPowerDeviceType.Touchpad: return "Touchpad"
        }
        return UPowerDeviceType.toString(d.type)
    }

    function lowDevice(d) {
        return d.percentage < 0.2 && d.state !== UPowerDeviceState.Charging
    }

    function duration(seconds) {
        const h = Math.floor(seconds / 3600)
        const m = Math.round((seconds % 3600) / 60)
        return h > 0 ? (m > 0 ? h + " h " + m + " min" : h + " h") : m + " min"
    }

    function connectionOf(d) {
        const p = (d.nativePath || "").toLowerCase()
        if (p.indexOf("hidpp") >= 0)
            return "USB receiver"
        if (p.indexOf("bluez") >= 0 || /([0-9a-f]{2}:){5}[0-9a-f]{2}/.test(p))
            return "Bluetooth"
        if (p.indexOf("usb") >= 0)
            return "USB"
        return ""
    }

    function statusOf(d) {
        if (d.state === UPowerDeviceState.Charging) return "Charging"
        if (d.state === UPowerDeviceState.FullyCharged) return "Full"
        if (root.lowDevice(d)) return "Charge soon"
        if (d.state === UPowerDeviceState.Discharging) return "On battery"
        return root.kindOf(d)
    }

    function detailOf(d) {
        const out = [root.kindOf(d)]
        const link = root.connectionOf(d)
        if (link !== "")
            out.push(link)
        if (d.state === UPowerDeviceState.Charging && d.timeToFull > 0)
            out.push("full in " + root.duration(d.timeToFull))
        else if (d.timeToEmpty > 0)
            out.push("about " + root.duration(d.timeToEmpty) + " left")
        if (d.healthSupported && d.healthPercentage > 0)
            out.push("health " + Math.round(d.healthPercentage > 1 ? d.healthPercentage : d.healthPercentage * 100) + "%")
        return out.join(", ")
    }

    readonly property real devicesMax: 214

    component Fact: Rectangle {
        id: fact
        property string k: ""
        property string v: ""
        property color ink: Colors.surfaceText
        property color dim: Colors.surfaceVariantText
        property int pos: 0
        property int total: 1
        property real outer: 18
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 10
        implicitHeight: factCol.implicitHeight + 16
        topLeftRadius: fact.pos === 0 ? fact.outer : 8
        bottomLeftRadius: fact.pos === 0 ? fact.outer : 8
        topRightRadius: fact.pos === fact.total - 1 ? fact.outer : 8
        bottomRightRadius: fact.pos === fact.total - 1 ? fact.outer : 8

        Column {
            id: factCol
            x: 10
            y: 8
            width: parent.width - 20
            spacing: 0
            CustomText { width: parent.width; content: fact.v; size: 14; weight: 600; customColor: fact.ink }
            CustomText { width: parent.width; content: fact.k; size: 11; weight: 400; wrapMode: Text.WordWrap; maximumLineCount: 2; customColor: fact.dim }
        }
    }

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 32

    ColumnLayout {
        id: col
        x: 16
        y: 16
        width: root.width - 32
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 2
            spacing: 10

            CustomText { Layout.fillWidth: true; content: "Battery"; size: 22; weight: 600 }

            Rectangle {
                implicitWidth: chipRow.implicitWidth + 22
                implicitHeight: 30
                radius: 10
                color: root.tint
                Behavior on color { EffectsColorAnim {} }

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 5
                    MaterialIconSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        content: root.chipIcon
                        iconSize: 16
                        fill: 1
                        customColor: root.onTint
                    }
                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        content: root.chipLabel
                        size: 12
                        weight: 500
                        customColor: root.onTint
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 178
            radius: 32
            color: root.tint
            Behavior on color { EffectsColorAnim {} }

            HeroTag { key: "battery"; item: ring; target: true }

            Item {
                id: ring
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 150
                height: 150

                property real sweep: root.spanTarget
                Behavior on sweep { SpatialAnim { speed: "slow" } }
                readonly property real endX: 75 + 56 * Math.cos((root.nowAngle + ring.sweep) * Math.PI / 180)
                readonly property real endY: 75 + 56 * Math.sin((root.nowAngle + ring.sweep) * Math.PI / 180)
                readonly property bool whole: root.plugged && !root.charging
                readonly property bool clockStyle: Settings.batteryRing === "clock"

                BatteryChargeRing {
                    anchors.fill: parent
                    visible: !ring.clockStyle
                    level: root.level
                    charging: root.charging
                    whole: root.full || ring.whole && root.level > 0.985
                    ink: root.onTint
                }

                Canvas {
                    id: dial
                    anchors.fill: parent
                    visible: ring.clockStyle
                    antialiasing: true

                    readonly property real sweep: ring.sweep
                    readonly property real origin: root.nowAngle
                    readonly property color ink: root.onTint
                    readonly property color ground: root.tint
                    onSweepChanged: requestPaint()
                    onOriginChanged: requestPaint()
                    onInkChanged: requestPaint()
                    onGroundChanged: requestPaint()
                    onVisibleChanged: if (visible) requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const c = 75, r = 56, rad = Math.PI / 180
                        for (var i = 0; i < 12; i++) {
                            const a = (i * 30 - 90) * rad
                            ctx.globalAlpha = i % 3 === 0 ? 0.9 : 0.5
                            ctx.fillStyle = dial.ink
                            ctx.beginPath()
                            ctx.arc(c + 70.5 * Math.cos(a), c + 70.5 * Math.sin(a), i % 3 === 0 ? 2.2 : 1.3, 0, Math.PI * 2)
                            ctx.fill()
                        }
                        ctx.lineWidth = 6
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.strokeStyle = dial.ink
                        ctx.globalAlpha = 0.2
                        ctx.beginPath()
                        ctx.arc(c, c, r, 0, Math.PI * 2)
                        ctx.stroke()
                        ctx.globalAlpha = 1
                        if (ring.whole && dial.sweep >= 359.5) {
                            ctx.beginPath()
                            ctx.arc(c, c, r, 0, Math.PI * 2)
                            ctx.stroke()
                            return
                        }
                        const sweep = dial.sweep
                        if (sweep > 0.5) {
                            const steps = Math.max(2, Math.ceil(sweep * 1.5))
                            ctx.beginPath()
                            for (var s = 0; s <= steps; s++) {
                                const t = s / steps
                                const env = Math.max(0, Math.min(1, t * sweep / 14, (1 - t) * sweep / 14))
                                const rr = r + 2 * env * Math.sin(sweep * t / 360 * 20 * Math.PI * 2)
                                const a = (dial.origin + sweep * t) * rad
                                if (s === 0)
                                    ctx.moveTo(c + rr * Math.cos(a), c + rr * Math.sin(a))
                                else
                                    ctx.lineTo(c + rr * Math.cos(a), c + rr * Math.sin(a))
                            }
                            ctx.stroke()
                        }
                        const n = dial.origin * rad
                        ctx.fillStyle = dial.ground
                        ctx.lineWidth = 3
                        ctx.beginPath()
                        ctx.arc(c + r * Math.cos(n), c + r * Math.sin(n), 6, 0, Math.PI * 2)
                        ctx.fill()
                        ctx.stroke()
                    }
                }

                MaterialShapes.ShapeCanvas {
                    visible: ring.clockStyle && !ring.whole && ring.sweep > 8
                    x: ring.endX - width / 2
                    y: ring.endY - height / 2
                    width: 21
                    height: 21
                    roundedPolygon: "cookie9"
                    color: root.onTint
                }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 2
                    spacing: -2

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 1
                        CustomText {
                            id: pct
                            content: Math.round(root.level * 100)
                            family: SettingsConfig.general?.displayFont || "Titan One"
                            renderType: Text.QtRendering
                            size: ring.clockStyle ? 32 : 38
                            weight: 400
                            customColor: root.onTint
                        }
                        CustomText {
                            anchors.baseline: pct.baseline
                            content: "%"
                            family: pct.family
                            renderType: Text.QtRendering
                            size: ring.clockStyle ? 16 : 19
                            weight: 400
                            customColor: root.onTint
                        }
                    }
                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: ring.whole ? (root.full ? "full" : "on AC") : root.known ? root.duration(root.hours * 3600) : "estimating"
                        size: 11
                        weight: 500
                        opacity: 0.85
                        customColor: root.onTint
                    }
                }
            }

            ColumnLayout {
                anchors.left: ring.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                CustomText {
                    Layout.fillWidth: true
                    content: root.charging ? "Full at about" : root.plugged ? "Power" : "Runs out at about"
                    size: 13
                    weight: 400
                    opacity: 0.85
                    customColor: root.onTint
                }

                Row {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    spacing: 5

                    CustomText {
                        id: big
                        readonly property bool timed: root.known && !ring.whole
                        content: big.timed ? root.endParts[0] : ring.whole ? "Plugged in" : "Estimating"
                        family: SettingsConfig.general?.displayFont || "Titan One"
                        renderType: Text.QtRendering
                        size: big.timed ? 40 : 26
                        weight: 400
                        customColor: root.onTint
                    }
                    CustomText {
                        anchors.baseline: big.baseline
                        visible: big.timed
                        content: root.endParts[1] ?? ""
                        size: 14
                        weight: 600
                        customColor: root.onTint
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        model: root.heroFacts

                        delegate: Fact {
                            required property var modelData
                            required property int index
                            pos: index
                            total: root.heroFacts.length
                            outer: 16
                            k: modelData.k
                            v: modelData.v
                            ink: root.onTint
                            dim: root.onTint
                            color: Qt.alpha(root.onTint, 0.14)
                        }
                    }
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            Layout.fillWidth: true
            implicitHeight: logCol.implicitHeight + 26
            radius: 24
            color: Colors.surfaceContainer

            ColumnLayout {
                id: logCol
                x: 14
                y: 14
                width: parent.width - 28
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    CustomText {
                        Layout.fillWidth: true
                        content: root.charging ? "Since you plugged in" : root.plugged ? "The last charge" : "Since you unplugged"
                        size: 15
                        weight: 600
                    }
                    CustomText {
                        visible: ServiceUPower.logSince > 0
                        content: root.plugged && !root.charging
                            ? (root.logged ? root.clockOf(new Date(ServiceUPower.logFirst)) + " to " + root.clockOf(new Date(ServiceUPower.logLast)) : "")
                            : root.span(clock.date.getTime() - ServiceUPower.logSince) + ", from " + root.clockOf(new Date(ServiceUPower.logSince))
                        size: 12
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 88

                    TrapezoidChart {
                        anchors.fill: parent
                        visible: root.logged
                        values: root.logged ? [ServiceUPower.logValues[0]].concat(ServiceUPower.logValues) : []
                        maxSlots: 36
                        lo: 0
                        hi: Math.max(1, ServiceUPower.logPeak * 1.12)
                        barColor: root.tint
                        gridValues: [Math.round(ServiceUPower.logAverage * 10) / 10]
                        suffix: " W"
                        gridLabelWidth: 44
                        gridColor: Qt.alpha(Colors.surfaceText, 0.5)
                        labelColor: Colors.surfaceVariantText
                        labelHeight: 0
                        tickHeight: 0
                        bottomOffset: 0
                        cornerRadius: 5
                        flatBars: true
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: !root.logged
                        spacing: 4
                        MaterialIconSymbol {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: root.plugged ? "power" : "monitoring"
                            iconSize: 24
                            customColor: Colors.outline
                        }
                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: root.plugged && !root.charging ? "The next charge will be drawn here" : "Power readings start within a minute"
                            size: 12
                            weight: 400
                            customColor: Colors.surfaceVariantText
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.logged
                    spacing: 2

                    Repeater {
                        model: root.logFacts

                        delegate: Fact {
                            required property var modelData
                            required property int index
                            pos: index
                            total: root.logFacts.length
                            k: modelData.k
                            v: modelData.v
                            color: Colors.surfaceContainerHigh
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 56

            M3ButtonGroup {
                anchors.left: parent.left
                anchors.right: parent.right
                height: 56
                fillWidth: true
                iconSize: 20
                textSize: 14
                inactiveColor: Colors.secondaryContainer
                inactiveTextColor: Colors.secondaryContainerText
                model: ServiceUPower.availableProfiles.map(p => ({ value: p.id, label: p.name, icon: p.icon, detail: root.modeDetail(p.id) }))
                activeCheck: value => ServiceUPower.powerProfile === value
                onSegmentClicked: value => ServiceUPower.setPowerProfile(value)
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(devCol.implicitHeight, root.devicesMax)
            visible: root.devices.length > 0

            Flickable {
                id: devFlick
                anchors.fill: parent
                contentWidth: width
                contentHeight: devCol.implicitHeight
                interactive: devFlick.contentHeight > devFlick.height + 1
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                ScrollBar.vertical: CustomScrollBar {}

                ColumnLayout {
                    id: devCol
                    width: devFlick.width
                    spacing: 2

                    Repeater {
                        model: root.devices

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool low: root.lowDevice(row.modelData)
                            readonly property real pct: Math.max(0, Math.min(1, row.modelData.percentage))
                            readonly property bool isFirst: row.index === 0
                            readonly property bool isLast: row.index === root.devices.length - 1
                            Layout.fillWidth: true
                            implicitHeight: 52
                            topLeftRadius: row.isFirst ? 22 : 8
                            topRightRadius: row.isFirst ? 22 : 8
                            bottomLeftRadius: row.isLast ? 22 : 8
                            bottomRightRadius: row.isLast ? 22 : 8
                            color: Colors.surfaceContainer

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 14
                                spacing: 10

                                Rectangle {
                                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                    implicitWidth: 34
                                    implicitHeight: 34
                                    radius: 12
                                    color: row.low ? Colors.errorContainer : Colors.surfaceContainerHigh
                                    MaterialIconSymbol {
                                        anchors.centerIn: parent
                                        content: root.iconFor(row.modelData)
                                        iconSize: 18
                                        fill: 1
                                        customColor: row.low ? Colors.errorContainerText : Colors.surfaceVariantText
                                    }
                                }

                                CustomText {
                                    Layout.fillWidth: true
                                    content: root.nameOf(row.modelData)
                                    size: 14
                                    weight: 400
                                    elide: Text.ElideRight
                                }

                                M3WavyProgressBar {
                                    Layout.preferredWidth: 92
                                    progress: row.pct
                                    waveAmplitude: 0
                                    activeThickness: 8
                                    trackThickness: 8
                                    activeColor: row.low ? Colors.error : Colors.secondary
                                    trackColor: Colors.surfaceContainerHighest
                                }

                                CustomText {
                                    Layout.preferredWidth: 40
                                    horizontalAlignment: Text.AlignRight
                                    content: Math.round(row.pct * 100) + "%"
                                    size: 14
                                    weight: 600
                                    customColor: row.low ? Colors.error : Colors.surfaceText
                                }
                            }

                            HoverHandler { id: rowHover }

                            CustomToolTip {
                                content: root.nameOf(row.modelData)
                                detail: root.statusOf(row.modelData) + ", " + root.detailOf(row.modelData)
                                visible: rowHover.hovered
                            }
                        }
                    }
                }
            }

            NumberAnimation {
                id: devScroll
                target: devFlick
                property: "contentY"
                duration: 240
                easing.type: Easing.OutCubic
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                enabled: devFlick.interactive
                onWheel: wheel => {
                    const goal = devScroll.running ? devScroll.to : devFlick.contentY
                    const max = Math.max(0, devFlick.contentHeight - devFlick.height)
                    devScroll.stop()
                    devScroll.from = devFlick.contentY
                    devScroll.to = Math.max(0, Math.min(max, goal - wheel.angleDelta.y * 0.9))
                    devScroll.start()
                }
            }

            ScrollFade {
                anchors.fill: parent
                flickable: devFlick
                color: Colors.surface
            }
        }
    }
}
