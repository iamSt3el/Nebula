pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.LockScreen as L
import qs.modules.services

Item {
    id: root
    anchors.fill: parent

    readonly property var cfg: SettingsConfig.lockscreen ?? ({})
    readonly property var greeterCfg: SettingsConfig.greeter ?? ({})
    readonly property string activeLayout: L.LockCatalog.normalize(root.cfg.layout)
    readonly property string activeGreeter: L.LockCatalog.normalize(root.greeterCfg.layout)
    property bool greeterInstalled: greeterFile.text().indexOf("greeter.qml") >= 0
    readonly property var clockFaces: [
        { value: "off", label: "Off" },
        { value: "display", label: "Display" },
        { value: "stencil", label: "Stencil" },
        { value: "matrix", label: "Matrix" }
    ]
    readonly property string clockScreen: root.cfg.clockScreen ?? "display"
    readonly property var fieldStyles: [
        { value: "split", label: "Split" },
        { value: "classic", label: "Classic" }
    ]
    readonly property var parts: [
        { key: "showDate", icon: "calendar_today", label: "Date", blurb: "Day and full date under the clock" },
        { key: "showStatus", icon: "battery_full", label: "Status", blurb: "Weather, battery, network, notifications" },
        { key: "showMusic", icon: "music_note", label: "Music", blurb: "Now playing and transport controls" },
        { key: "showPower", icon: "power_settings_new", label: "Power", blurb: "Sleep, restart and shut down" },
        { key: "greeterAvatar", icon: "person", label: "Your picture", blurb: "Your profile picture next to your name" }
    ]
    readonly property var lockParts: ["showDate", "showStatus", "showMusic", "showPower"]
    readonly property var loginParts: ["showDate", "showPower", "greeterAvatar"]

    function patch(o) {
        const base = Object.assign({}, SettingsConfig.lockscreen)
        delete base.clockStyle
        delete base.placement
        base.layout = L.LockCatalog.normalize(base.layout)
        SettingsConfig.lockscreen = Object.assign(base, o)
    }

    function pick(side, style) {
        if (side === "lock")
            root.patch({ layout: style })
        else
            SettingsConfig.greeter = Object.assign({}, SettingsConfig.greeter, { layout: style })
    }

    FileView {
        id: greeterFile
        path: "/etc/greetd/nebula-greeter.sh"
        blockLoading: true
        printErrors: false
    }

    Process {
        running: true
        command: ["bash", "-c",
            "systemctl is-enabled greetd >/dev/null 2>&1 "
            + "&& grep -rqs -e greeter.qml /etc/greetd/ "
            + "&& echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: root.greeterInstalled = text.trim() === "yes"
        }
    }

    readonly property var sleep: SettingsConfig.sleep ?? ({})
    readonly property var stages: [
        { key: "dim", icon: "brightness_low", title: "Dim the screen", subtitle: "Drops the backlight; restores on any input" },
        { key: "lock", icon: "lock", title: "Lock", subtitle: "Shows the lock screen" },
        { key: "screenOff", icon: "desktop_access_disabled", title: "Screen off", subtitle: "Powers the display down without suspending" },
        { key: "suspend", icon: "bedtime", title: "Suspend", subtitle: "Sleeps the machine; locks first" }
    ]

    function patchSleep(key, value) {
        const p = {}
        p[key] = value
        SettingsConfig.sleep = Object.assign({}, SettingsConfig.sleep, p)
        ServiceIdle.schedule()
    }

    function on(key) {
        return root.sleep[key + "Enabled"] ?? false
    }

    function minutes(key) {
        return root.sleep[key + "Minutes"] ?? 10
    }

    readonly property bool orderOk: {
        let last = 0
        for (const s of root.stages) {
            if (!root.on(s.key))
                continue
            if (root.minutes(s.key) < last)
                return false
            last = root.minutes(s.key)
        }
        return true
    }

    readonly property var lastStage: {
        for (let i = root.stages.length - 1; i >= 0; i--)
            if (root.on(root.stages[i].key))
                return root.stages[i]
        return null
    }

    readonly property string summary: {
        const parts = []
        for (const s of root.stages)
            if (root.on(s.key))
                parts.push(s.title.toLowerCase() + " at " + root.minutes(s.key) + " min")
        return parts.length ? parts.join(", ") : "Nothing happens when you step away"
    }

    readonly property var shortNames: ({ dim: "Dim", lock: "Lock", screenOff: "Screen off", suspend: "Suspend" })

    StageView {
        id: stageView

        StagePage {
            id: front
            stageId: "front"

            LockPickerCard {
                id: picker
                title: "Lock screen"
                lockStyle: root.activeLayout
                loginStyle: root.activeGreeter
                login: root.greeterInstalled
                flick: front.flickable
                onPicked: (side, style) => root.pick(side, style)

                LockShownRow {
                    icon: "visibility"
                    title: "Shown on it"
                    parts: root.parts
                    present: picker.side === "lock" ? root.lockParts : root.loginParts
                    checked: key => root.cfg[key] ?? true
                    onToggled: (key, on) => {
                        const o = {}
                        o[key] = on
                        root.patch(o)
                    }
                }

                Item {
                    id: clockFold
                    readonly property bool isCustomCard: true
                    readonly property bool autoRadius: false
                    readonly property bool stageDense: true
                    readonly property bool stageCardBody: true
                    property real fold: picker.side === "lock" ? 1 : 0
                    Behavior on fold { SpatialAnim {} }
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(0, Math.round(clockRow.implicitHeight * clockFold.fold))
                    visible: clockFold.fold > 0.01
                    opacity: Math.max(0, Math.min(1, clockFold.fold))
                    enabled: picker.side === "lock"
                    clip: clockFold.fold < 0.999

                    StageChoiceRow {
                        id: clockRow
                        width: parent.width
                        autoRadius: false
                        topRadius: 5
                        bottomRadius: 5
                        icon: "schedule"
                        title: "Clock screen"
                        subtitle: root.clockScreen === "off" ? "The lock screen shows straight away" : "A large clock first; any key brings up the lock screen"
                        options: root.clockFaces
                        current: root.clockScreen
                        onPicked: v => root.patch({ clockScreen: v })
                    }
                }

                StageChoiceRow {
                    icon: "password"
                    title: "Password field"
                    subtitle: root.greeterInstalled ? "Used on both screens" : "How the password box looks while you type"
                    options: root.fieldStyles
                    current: root.cfg.field ?? "split"
                    onPicked: v => root.patch({ field: v })
                }
            }

            StageGap { slim: true }

            CustomCard {
                autoRadius: false; topRadius: 28; bottomRadius: 28

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Layout.leftMargin: 6
                    spacing: 14

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        CustomText {
                            Layout.fillWidth: true
                            content: !root.lastStage ? "Always awake"
                                : root.lastStage.key === "suspend" ? "Asleep after " + root.minutes("suspend") + " min"
                                : root.lastStage.title + " after " + root.minutes(root.lastStage.key) + " min"
                            family: SettingsConfig.general.displayFont ?? "Rubik"
                            renderType: Text.QtRendering
                            size: 28
                            elide: Text.ElideRight
                        }

                        CustomText {
                            Layout.fillWidth: true
                            content: root.summary.charAt(0).toUpperCase() + root.summary.slice(1)
                            size: 13
                            wrapMode: Text.WordWrap
                            customColor: Colors.outline
                        }
                    }

                    M3Button {
                        Layout.alignment: Qt.AlignTop
                        icon: "lock"
                        label: "Lock now"
                        onClicked: {
                            GlobalStates.settingsOpen = false
                            GlobalStates.lockRequested()
                        }
                    }
                }

                Item {
                    id: timeline
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    implicitHeight: 124

                    readonly property real trackY: 62
                    property string dragKey: ""
                    property int dragMin: 0
                    property int frozenSpan: 0
                    readonly property int fitSpan: {
                        let m = 0
                        for (const s of root.stages)
                            if (root.on(s.key))
                                m = Math.max(m, root.minutes(s.key))
                        return Math.max(15, Math.ceil(m * 1.15 / 5) * 5)
                    }
                    readonly property int span: timeline.frozenSpan > 0 ? timeline.frozenSpan : timeline.fitSpan

                    function minutesOf(key) {
                        return key === timeline.dragKey ? timeline.dragMin : root.minutes(key)
                    }
                    readonly property int tickStep: timeline.span <= 40 ? 5 : timeline.span <= 80 ? 10 : 20
                    readonly property var marks: {
                        const on = root.stages.filter(s => root.on(s.key))
                        return on.filter(s => s.key !== "lock").concat(on.filter(s => s.key === "lock"))
                    }

                    function pos(min) {
                        return Math.round(min / timeline.span * timeline.width)
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        x: 0
                        y: timeline.trackY - 4
                        width: parent.width
                        height: 8
                        radius: 4
                        color: Colors.surfaceContainerHighest
                    }

                    Rectangle {
                        visible: root.lastStage !== null
                        x: 0
                        y: timeline.trackY - 4
                        width: root.lastStage ? timeline.pos(Math.max(...timeline.marks.map(m => timeline.minutesOf(m.key)))) : 0
                        height: 8
                        radius: 4
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Colors.primaryContainer }
                            GradientStop { position: 0.4; color: Colors.primary }
                            GradientStop { position: 1.0; color: Colors.secondary }
                        }
                    }

                    CustomText {
                        visible: root.lastStage === null
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: timeline.trackY - 34
                        content: "Switch on a step below to place it here"
                        size: 12
                        customColor: Colors.outline
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        x: -7
                        y: timeline.trackY - 7
                        width: 14
                        height: 14
                        radius: 7
                        color: Colors.surfaceText
                        border.width: 3
                        border.color: Colors.surfaceContainerHigh
                    }

                    Repeater {
                        model: timeline.marks

                        Item {
                            id: mark
                            required property var modelData
                            readonly property bool isLock: mark.modelData.key === "lock"
                            readonly property bool dragging: timeline.dragKey === mark.modelData.key
                            readonly property real cx: timeline.pos(timeline.minutesOf(mark.modelData.key))
                            x: mark.cx - width / 2
                            y: 0
                            z: mark.dragging ? 2 : mark.isLock ? 1 : 0
                            width: 120
                            height: timeline.height

                            CustomText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: mark.isLock ? timeline.trackY + 30 : timeline.trackY - 42
                                content: root.shortNames[mark.modelData.key] + " · " + timeline.minutesOf(mark.modelData.key) + (mark.isLock || mark.dragging ? " min" : "")
                                size: 12
                                weight: mark.isLock ? 600 : 500
                                customColor: mark.isLock ? Colors.primary : Colors.surfaceText
                            }

                            Rectangle {
                                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                id: node
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: timeline.trackY - height / 2
                                width: (mark.isLock ? 48 : 36) + (mark.dragging ? 6 : nodeArea.containsMouse ? 4 : 0)
                                height: width
                                radius: mark.isLock ? 16 : 18
                                color: mark.isLock ? Colors.primary : Colors.surfaceContainerHighest
                                border.width: 4
                                border.color: Colors.surfaceContainerHigh

                                MaterialIconSymbol {
                                    anchors.centerIn: parent
                                    content: mark.modelData.icon
                                    iconSize: mark.isLock ? 22 : 18
                                    fill: 1
                                    customColor: mark.isLock ? Colors.primaryText : Colors.primary
                                }

                                Behavior on width { SpatialAnim { speed: "fast" } }

                                MouseArea {
                                    id: nodeArea
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                    function minuteAt(mouse) {
                                        const px = nodeArea.mapToItem(timeline, mouse.x, mouse.y).x
                                        return Math.max(1, Math.min(120, Math.round(px / Math.max(1, timeline.width) * timeline.span)))
                                    }

                                    onPressed: mouse => {
                                        timeline.frozenSpan = timeline.fitSpan
                                        timeline.dragMin = root.minutes(mark.modelData.key)
                                        timeline.dragKey = mark.modelData.key
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed)
                                            return
                                        const m = nodeArea.minuteAt(mouse)
                                        if (m >= timeline.span && timeline.span < 120)
                                            timeline.frozenSpan = Math.min(120, timeline.span + 5)
                                        timeline.dragMin = m
                                    }
                                    onReleased: {
                                        const key = timeline.dragKey
                                        const value = timeline.dragMin
                                        timeline.dragKey = ""
                                        timeline.frozenSpan = 0
                                        if (key !== "" && value !== root.minutes(key))
                                            root.patchSleep(key + "Minutes", value)
                                    }
                                    onCanceled: {
                                        timeline.dragKey = ""
                                        timeline.frozenSpan = 0
                                    }
                                }
                            }
                        }
                    }

                    Repeater {
                        model: Math.floor(timeline.span / timeline.tickStep) + 1

                        CustomText {
                            required property int index
                            readonly property real cx: timeline.pos(index * timeline.tickStep)
                            x: Math.max(0, Math.min(timeline.width - width, cx - width / 2))
                            y: timeline.height - height
                            content: index * timeline.tickStep + (index === Math.floor(timeline.span / timeline.tickStep) ? " min" : "")
                            size: 11
                            customColor: Colors.outline
                        }
                    }
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    visible: !root.orderOk
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 16
                    color: Qt.alpha(Colors.error, 0.13)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 10

                        MaterialIconSymbol { content: "warning"; iconSize: 18; customColor: Colors.error }
                        CustomText {
                            Layout.fillWidth: true
                            content: "A later step fires before an earlier one, so it will never run."
                            size: 12
                            customColor: Colors.error
                        }
                    }
                }

            }

            StageCard {
                icon: "schedule"
                title: "When you step away"
                subtitle: "Minutes without any input"

                StageSwitchRow {
                    icon: "coffee"
                    title: "Stay awake"
                    subtitle: "Pauses all of these until you turn it off"
                    checked: ServiceIdleInhibit.active
                    onToggled: on => ServiceIdleInhibit.active = on
                }

                LockStepRow { stage: root.stages[0]; on: root.on(key); minutes: root.minutes(key); onChanged: (field, v) => root.patchSleep(key + field, v) }

                StageLevelRow {
                    icon: "brightness_medium"
                    dimmed: !root.on("dim")
                    title: "Dimmed brightness"
                    subtitle: "Avoid 0 on OLED screens"
                    from: 5
                    to: 100
                    step: 5
                    current: root.sleep.dimLevel ?? 10
                    format: v => Math.round(v) + "%"
                    onCommitted: v => root.patchSleep("dimLevel", Math.round(v))

                    Item { Layout.preferredWidth: 52 }
                }

                LockStepRow { stage: root.stages[1]; on: root.on(key); minutes: root.minutes(key); onChanged: (field, v) => root.patchSleep(key + field, v) }
                LockStepRow { stage: root.stages[2]; on: root.on(key); minutes: root.minutes(key); onChanged: (field, v) => root.patchSleep(key + field, v) }
                LockStepRow { stage: root.stages[3]; on: root.on(key); minutes: root.minutes(key); onChanged: (field, v) => root.patchSleep(key + field, v) }
            }

            StageGap { slim: true }

            StageChoiceRow {
                icon: "energy_savings_leaf"
                title: "Power mode"
                subtitle: "Battery life against speed"
                options: ServiceUPower.availableProfiles.map(p => ({ value: p.id, label: p.name }))
                current: ServiceUPower.powerProfile
                onPicked: v => ServiceUPower.setPowerProfile(v)
            }
        }
    }
}
