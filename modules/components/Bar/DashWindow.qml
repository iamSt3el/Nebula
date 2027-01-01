pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property var actions: null
    property int tileRev: 0
    property real topLeftRadius: 28
    property real topRightRadius: 28
    property real bottomLeftRadius: 28
    property real bottomRightRadius: 28
    signal opened(string key)

    readonly property var cfg: SettingsConfig.general
    readonly property var plan: ServiceDashScene.plan
    readonly property bool showChip: root.cfg.dashProfile ?? true
    readonly property bool showToggles: root.cfg.dashToggles ?? true
    readonly property bool showMedia: (root.cfg.dashMedia ?? true) && !!ServiceMusic.activePlayer
    readonly property bool showStats: root.cfg.dashStats ?? true
    readonly property string levels: (root.cfg.dashSliders ?? true) ? root.plan.sliders : ""
    readonly property bool stacked: root.plan.kind === "stack"
    readonly property bool use24: BarLayout.opt("clock", "use24") === true
    readonly property var pillarAt: ({ "sides": [[12, 222], [396, 222]], "right": [[320, 28], [384, 28]], "left": [[24, 28], [88, 28]] })[root.levels] ?? []
    property bool settled: false

    implicitWidth: 460
    implicitHeight: 680

    function tileOf(key) {
        for (let i = 0; i < toggleRep.count; i++) {
            const t = toggleRep.itemAt(i)
            if (t && t.info.key === key)
                return t
        }
        return null
    }

    function _bright(c) {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }

    function _toneY(l) {
        return l > 8 ? Math.pow((l + 16) / 116, 3) : l / 903.3
    }

    function _gap(a, b) {
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05)
    }

    readonly property color ink: {
        const back = root.plan.lum.map(root._toneY)
        const roles = [Colors.primary, Colors.primaryContainer, Colors.primaryFixedDim, Colors.inversePrimary, Colors.primaryText,
            Colors.primaryContainerText, Colors.surfaceText, Colors.surface, Colors.inverseSurfaceText]
        let best = roles[0], top = -1
        for (const r of roles) {
            const y = root._bright(Qt.color(r))
            const mid = root._gap(y, back[1])
            const low = Math.min(root._gap(y, back[0]), root._gap(y, back[2]))
            const side = (y > back[1]) === root.plan.light
            if (side && mid >= 4.5 && low >= 2.4)
                return Qt.color(r)
            const score = mid + 2 * low + (side ? 2 : 0)
            if (score > top) {
                top = score
                best = r
            }
        }
        return Qt.color(best)
    }

    Timer {
        interval: 600
        running: true
        onTriggered: root.settled = true
    }

    SystemClock {
        id: now
        precision: SystemClock.Minutes
    }
    readonly property string hourText: {
        const h = root.use24 ? now.hours : (now.hours % 12 || 12)
        return root.stacked || root.use24 || (root.plan.pad ?? false) ? String(h).padStart(2, "0") : String(h)
    }
    readonly property string minuteText: String(now.minutes).padStart(2, "0")

    ClippingRectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: root.plan.back

        Item {
            id: scene
            x: Math.round((root.width - width) / 2)
            width: 460
            height: 680

            Image {
                anchors.fill: parent
                source: root.plan.image
                retainWhileLoading: true
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
            }

            Rectangle {
                visible: root.plan.plain ?? false
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Colors.scrim, 0.45) }
                    GradientStop { position: 0.45; color: Qt.alpha(Colors.scrim, 0) }
                }
            }

            Image {
                id: front
                visible: false
                source: root.plan.cut
                retainWhileLoading: !(root.plan.plain ?? false)
                asynchronous: true
                mipmap: true
            }

            Item {
                id: digits
                anchors.fill: parent
                layer.enabled: root.plan.cut !== "" && front.status === Image.Ready
                layer.smooth: true
                layer.samplerName: "back"
                layer.effect: ShaderEffect {
                    readonly property var near: front
                    readonly property var map: front
                    readonly property vector4d area: Qt.vector4d(root.plan.cutBox[0] / digits.width, root.plan.cutBox[1] / digits.height,
                                                                 root.plan.cutBox[2] / digits.width, root.plan.cutBox[3] / digits.height)
                    readonly property vector4d whole: Qt.vector4d(0, 0, 1, 1)
                    readonly property real keep: 1
                    readonly property real feather: 0
                    readonly property real cut: 2
                    readonly property real mapped: 0
                    fragmentShader: Qt.resolvedUrl(Quickshell.shellPath("shaders/qsb/behind.frag.qsb"))
                }

                DashSceneDigits {
                    text: root.stacked ? root.hourText : root.hourText + ":" + root.minuteText
                    holdColon: root.plan.cut !== ""
                    box: Qt.rect(root.plan.clock[0], root.plan.clock[1], root.plan.clock[2], root.plan.clock[3])
                    color: root.ink
                }

                DashSceneDigits {
                    visible: root.stacked
                    text: root.minuteText
                    box: Qt.rect(root.plan.clock[0], root.plan.clock[1] + root.plan.clock[3] + root.plan.gap, root.plan.clock[2], root.plan.clock[3])
                    color: root.ink
                }
            }

            Repeater {
                model: root.pillarAt.length

                DashLevel {
                    required property int index
                    x: root.pillarAt[index][0]
                    y: root.pillarAt[index][1]
                    width: 52
                    height: 206
                    vertical: true
                    kind: index === 0 ? "brightness" : "volume"
                }
            }
        }

        Rectangle {
            id: chip
            readonly property real side: root.plan.clock[0] + root.plan.clock[2] / 2
            readonly property bool low: root.plan.chipAt === "bottom"
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.showChip
            x: Math.round(scene.x + (chip.low || root.plan.chipAt === "top" || Math.abs(chip.side - 230) <= 30 ? (460 - width) / 2
                : chip.side < 200 ? root.plan.chip[0] : root.plan.chip[0] + 204 - width))
            y: chip.low ? sheet.y - height - 18 : root.plan.chip[1]
            width: chipRow.implicitWidth + 32
            height: 36
            radius: 18
            color: Colors.surface

            RowLayout {
                id: chipRow
                anchors.centerIn: parent
                spacing: 8

                CustomText {
                    readonly property string full: Qt.formatDate(now.date, "dddd d MMMM")
                    content: full.length > 18 ? Qt.formatDate(now.date, "ddd d MMMM") : full
                    size: 14
                    weight: 700
                }
                MaterialIconSymbol {
                    visible: temp.visible
                    content: Features.weather ? ServiceWeather.weatherIconPath.icon : ""
                    iconSize: 18
                    fill: 1
                    customColor: Colors.tertiary
                }
                CustomText {
                    id: temp
                    visible: Features.weather && ServiceWeather.currentCondition !== null
                    content: Features.weather ? ServiceWeather.temperature : ""
                    size: 14
                    weight: 700
                }
            }
        }

        Rectangle {
            id: sheet
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: root.settled; SpatialAnim { speed: "fast" } }
            visible: root.showMedia || root.showToggles || root.showStats || root.levels === "sheet"
            x: 12
            y: root.height - 12 - height
            width: root.width - 24
            height: sheet.visible ? rows.implicitHeight + 28 : 0
            radius: 28
            color: Colors.surface
            clip: heightMoving.running

            Timer {
                id: heightMoving
                interval: 500
            }
            onHeightChanged: if (root.settled) heightMoving.restart()

            ColumnLayout {
                id: rows
                x: 14
                y: 14
                width: parent.width - 28
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    Layout.rightMargin: 4
                    visible: root.showMedia
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        CustomText {
                            Layout.fillWidth: true
                            content: ServiceMusic.activeTrack?.title || "Nothing playing"
                            size: 16
                            weight: 700
                        }
                        CustomText {
                            readonly property string artist: ServiceMusic.activeTrack?.artist ?? ""
                            Layout.fillWidth: true
                            content: (artist !== "" ? artist + ", " : "") + ServiceMusic.formatTime(ServiceMusic.activePlayer?.position ?? 0)
                                + (ServiceMusic.trackLength > 0 ? " of " + ServiceMusic.formatTime(ServiceMusic.trackLength) : "")
                            size: 13
                            weight: 500
                            customColor: Colors.surfaceVariantText
                        }
                    }

                    M3IconButton {
                        implicitWidth: 38
                        implicitHeight: 38
                        icon: "skip_previous"
                        iconSize: 24
                        iconFill: 1
                        opacity: ServiceMusic.canGoPrevious ? 1 : 0.35
                        onClicked: if (ServiceMusic.canGoPrevious) ServiceMusic.previous()
                    }
                    MusicShapeButton {
                        shape: "cookie9"
                        pressShape: "circle"
                        side: 52
                        iconSize: 26
                        icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
                        tone: Colors.tertiary
                        iconColor: Colors.tertiaryText
                        usable: ServiceMusic.canTogglePlaying
                        onTapped: ServiceMusic.togglePlaying()
                    }
                    M3IconButton {
                        implicitWidth: 38
                        implicitHeight: 38
                        icon: "skip_next"
                        iconSize: 24
                        iconFill: 1
                        opacity: ServiceMusic.canGoNext ? 1 : 0.35
                        onClicked: if (ServiceMusic.canGoNext) ServiceMusic.next()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.levels === "sheet"
                    spacing: 8

                    Repeater {
                        model: root.levels === "sheet" ? 2 : 0

                        DashLevel {
                            required property int index
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 46
                            kind: index === 0 ? "brightness" : "volume"
                            base: Colors.surfaceContainerHigh
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.showToggles
                    spacing: 4

                    Repeater {
                        id: toggleRep
                        onItemAdded: root.tileRev++
                        model: root.actions ? root.actions.pick(["wifi", "bluetooth", "dnd", "caffeine", "reading", "game"]) : []

                        DashToggle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            variant: "icon"
                            info: modelData
                            expandable: modelData.key === "wifi" || modelData.key === "bluetooth" || modelData.key === "reading"
                            onClicked: root.actions.fire(modelData.key)
                            onOpened: root.opened(modelData.key)
                        }
                    }

                    DashToggle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        variant: "icon"
                        info: ({ key: "settings", icon: "settings", label: "Settings" })
                        onClicked: root.actions.settings()
                    }
                    DashToggle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        variant: "icon"
                        info: ({ key: "power", icon: "power_settings_new", label: "Power" })
                        offInk: Colors.error
                        onClicked: root.actions.power()
                    }
                }

                RowLayout {
                    id: stats
                    readonly property var list: [
                        { label: "CPU", value: Math.round(ServiceSystemInfo.cpuUsage * 100) + "%", warn: ServiceSystemInfo.cpuUsage > 0.9 },
                        { label: "Heat", value: Math.round(ServiceSystemInfo.cpuTemp) + "°", warn: ServiceSystemInfo.cpuTemp >= 85 },
                        { label: "Memory", value: Math.round(ServiceSystemInfo.memUsage * 100) + "%", warn: ServiceSystemInfo.memUsage > 0.9 },
                        { label: "Disk", value: Math.round(ServiceSystemInfo.diskUsage * 100) + "%", warn: ServiceSystemInfo.diskUsage > 0.9 },
                        { label: "Battery", value: ServiceUPower.powerLevel > 0.985 ? "Full" : Math.round(ServiceUPower.powerLevel * 100) + "%", warn: ServiceUPower.powerLevel < 0.15 }
                    ]
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    visible: root.showStats
                    spacing: 0

                    Repeater {
                        model: ServiceUPower.cell !== null ? 5 : 4

                        RowLayout {
                            id: stat
                            required property int index
                            readonly property var info: stats.list[stat.index]
                            Layout.fillWidth: true
                            spacing: 4

                            Item { Layout.fillWidth: true; visible: stat.index > 0 }
                            CustomText { content: stat.info.label; size: 13; weight: 500; customColor: Colors.surfaceVariantText }
                            CustomText { content: stat.info.value; size: 13; weight: 700; customColor: stat.info.warn ? Colors.error : Colors.surfaceText }
                        }
                    }
                }
            }
        }
    }
}
