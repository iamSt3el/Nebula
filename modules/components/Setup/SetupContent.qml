import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property bool installMode: false
    property bool updateMode: false
    property string phase: "idle"
    property string applyState: "todo"
    property string pullState: "todo"
    property string pullError: ""
    property string _pw: ""
    property bool showLog: false

    readonly property bool busy: root.phase === "running" || root.phase === "applying"
    readonly property bool wantsKeyboard: password.open

    readonly property int secsLeft: {
        let n = 0
        for (const row of setup.plan)
            if (plan.rowState(row) !== "done")
                n += row.secs
        return n
    }

    signal closed

    function minutes(secs) {
        return secs < 60 ? "Under a minute" : "About " + Math.round(secs / 60) + " min"
    }

    function install() {
        if (setup.needsPassword)
            password.show()
        else
            root.begin("")
    }

    function begin(pw) {
        root.phase = "running"
        root.applyState = "todo"
        if (root.updateMode && root.pullState !== "done") {
            root._pw = pw
            root.pullState = "running"
            root.pullError = ""
            pullProc.running = true
            return
        }
        root.runSteps(pw)
    }

    function afterPull(ok, text) {
        const pw = root._pw
        root._pw = ""
        if (!ok) {
            root.pullState = "failed"
            root.pullError = text.trim() !== "" ? text.trim() : "Could not get the new version."
            root.phase = "failed"
            return
        }
        root.pullState = "done"
        root.runSteps(pw)
    }

    function runSteps(pw) {
        if (setup.runGroups.length === 0) {
            root.applyAll()
            return
        }
        runner.start(setup.runGroups, setup.runArgs(), pw)
    }

    function saveSettings() {
        const plain = {}
        const keyed = {}
        for (const f of setup.featureList) {
            const on = !!setup.feats[f.id]
            if (f.key) {
                keyed[f.key[0]] = keyed[f.key[0]] ?? {}
                keyed[f.key[0]][f.key[1]] = on
            } else {
                plain[f.id] = on
            }
        }
        const saved = SettingsConfig.features ?? {}
        if (root.installMode)
            for (const id of setup.hiddenFeatures)
                if (saved[id] === undefined && Features.byId[id])
                    plain[id] = Features.byId[id].fresh
        SettingsConfig.features = Object.assign({}, saved, plain)
        for (const section in keyed)
            SettingsConfig[section] = Object.assign({}, SettingsConfig[section] ?? {}, keyed[section])
        SettingsConfig.theme = Object.assign({}, SettingsConfig.theme ?? {}, { matugenScheme: setup.scheme, matugenTheme: setup.mode })
    }

    function applyAll() {
        root.phase = "applying"
        root.applyState = "running"
        if (root.updateMode) {
            restartProc.running = true
            return
        }
        root.saveSettings()
        if (setup.wallpaper !== "" && (root.installMode || setup.lookChanged)) {
            wallProc.command = [setup.cli, "wallpaper", "set", setup.wallpaper, "--scheme", setup.scheme, "--mode", setup.mode]
            wallProc.running = true
        } else {
            root.afterWallpaper()
        }
    }

    function afterWallpaper() {
        if (root.installMode)
            startProc.running = true
        else
            root.finish()
    }

    function finish() {
        root.applyState = "done"
        root.phase = "done"
    }

    onPhaseChanged: if (root.phase === "done") logo.playAfter("done")

    radius: 28
    color: Colors.surface
    focus: true

    Keys.onEscapePressed: {
        if (password.open)
            password.open = false
        else if (!root.busy)
            root.closed()
    }

    SetupState {
        id: setup
        installMode: root.installMode
        updateMode: root.updateMode
    }

    SetupRunner {
        id: runner
        onEnded: ok => {
            if (ok) {
                root.applyAll()
            } else {
                root.phase = "failed"
                root.showLog = true
            }
        }
        onWaitingForAnswerChanged: if (runner.waitingForAnswer) root.showLog = true
    }

    Process {
        id: wallProc
        onExited: root.afterWallpaper()
    }

    Process {
        id: pullProc
        command: [setup.cli, "update", "pull"]
        stderr: StdioCollector { id: pullErr }
        onExited: code => root.afterPull(code === 0, pullErr.text)
    }

    Process {
        id: restartProc
        command: [setup.cli, "restart"]
        onExited: root.finish()
    }

    Process {
        id: startProc
        command: [setup.cli, "start"]
        onExited: root.finish()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 18
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            NebulaLogo {
                id: logo
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                tonal: true
                working: root.busy
            }

            CustomText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                content: root.updateMode ? (root.phase === "done" ? "Nebula is up to date"
                                            : root.busy ? "Updating Nebula"
                                            : root.phase === "failed" ? "Update stopped"
                                            : "Update Nebula")
                       : root.phase === "done" ? (root.installMode ? "Nebula is ready" : "All set")
                       : root.busy ? (root.installMode ? "Setting up Nebula" : "Applying")
                       : root.phase === "failed" ? "Setup stopped"
                       : root.installMode ? "Set up Nebula" : "Nebula setup"
                family: SettingsConfig.general.displayFont ?? "Titan One"
                renderType: Text.QtRendering
                size: 30
                weight: 400
            }

            Rectangle {
                implicitHeight: 32
                implicitWidth: etaRow.implicitWidth + 24
                radius: 8
                color: "transparent"
                border.width: 1
                border.color: Colors.outlineVariant

                RowLayout {
                    id: etaRow

                    anchors.centerIn: parent
                    spacing: 6

                    MaterialIconSymbol {
                        content: root.phase === "done" ? "check" : "schedule"
                        iconSize: 18
                        customColor: Colors.surfaceVariantText
                    }

                    CustomText {
                        content: root.phase === "done" ? "Finished"
                               : root.phase === "failed" ? "Stopped"
                               : root.busy ? root.minutes(root.secsLeft) + " left"
                               : root.minutes(setup.planSecs)
                        size: 13
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }
            }

            M3IconButton {
                visible: !root.busy
                implicitWidth: 40
                implicitHeight: 40
                icon: "close"
                iconSize: 22
                onClicked: root.closed()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 16

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    anchors.fill: parent
                    visible: root.updateMode && !root.showLog
                    contentHeight: updateCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    ColumnLayout {
                        id: updateCol

                        width: parent.width
                        spacing: 12

                        SetupChanges {
                            Layout.fillWidth: true
                            setup: setup
                        }

                        SetupSection {
                            Layout.fillWidth: true
                            title: "What stays"

                            Repeater {
                                model: [
                                    { icon: "tune", text: "Your settings, layouts and widgets" },
                                    { icon: "wallpaper", text: "Wallpapers and the colour palette" },
                                    { icon: "keyboard", text: "Your own hyprland.lua; only ~/.config/hypr/nebula/ is refreshed" }
                                ]

                                RowLayout {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    spacing: 12

                                    MaterialIconSymbol {
                                        content: modelData.icon
                                        iconSize: 18
                                        customColor: Colors.surfaceVariantText
                                    }

                                    CustomText {
                                        Layout.fillWidth: true
                                        content: modelData.text
                                        size: 13
                                        weight: 400
                                        customColor: Colors.surfaceText
                                    }
                                }
                            }
                        }
                    }
                }

                Flickable {
                    id: choices

                    anchors.fill: parent
                    visible: !root.updateMode && !root.showLog
                    contentHeight: grid.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height
                    enabled: root.phase === "idle"
                    opacity: root.phase === "idle" ? 1 : 0.45

                    Behavior on opacity {
                        NumberAnimation { duration: 220 }
                    }

                    GridLayout {
                        id: grid

                        width: choices.width
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 12

                        SetupSystem {
                            setup: setup
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                        }

                        SetupLook {
                            setup: setup
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                        }

                        SetupHyprland {
                            setup: setup
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                        }

                        SetupTerminal {
                            setup: setup
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                        }

                        SetupFeatures {
                            setup: setup
                            Layout.columnSpan: 2
                            Layout.fillWidth: true
                        }
                    }
                }

                SetupLog {
                    anchors.fill: parent
                    visible: root.showLog
                    runner: runner
                }
            }

            SetupPlan {
                id: plan

                Layout.preferredWidth: 330
                Layout.fillHeight: true
                setup: setup
                runner: runner
                phase: root.phase
                applyState: root.applyState
                pullState: root.pullState
                pullError: root.pullError
                showLog: root.showLog
                onInstall: root.install()
                onToggleLog: root.showLog = !root.showLog
                onClose: root.closed()
            }
        }
    }

    SetupPassword {
        id: password
        anchors.fill: parent
        onAccepted: pw => root.begin(pw)
    }
}
