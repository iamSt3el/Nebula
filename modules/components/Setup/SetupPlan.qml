import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    required property SetupState setup
    required property SetupRunner runner
    required property string phase
    required property string applyState
    property string pullState: "todo"
    property string pullError: ""
    required property bool showLog

    signal install
    signal toggleLog
    signal close

    function rowState(row) {
        if (root.phase === "idle")
            return "todo"
        if (row.id === "apply")
            return root.applyState
        if (row.id === "pull")
            return root.pullState
        const s = row.groups.map(g => root.runner.states[g] ?? "todo")
        if (s.indexOf("failed") >= 0)
            return "failed"
        if (s.indexOf("running") >= 0)
            return "running"
        if (s.every(v => v === "done"))
            return "done"
        if (s.indexOf("done") >= 0)
            return "running"
        return "todo"
    }

    readonly property int doneCount: {
        let n = 0
        for (const row of root.setup.plan)
            if (root.rowState(row) === "done")
                n++
        return n
    }

    radius: 24
    color: Colors.surfaceContainer

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 2

        CustomText {
            Layout.bottomMargin: 6
            content: root.phase === "idle" ? "The plan" : root.phase === "done" ? "All done" : "Progress"
            size: 15
            weight: 500
        }

        Repeater {
            model: root.setup.plan

            RowLayout {
                id: planRow

                required property var modelData
                readonly property string st: root.rowState(planRow.modelData)

                Layout.fillWidth: true
                Layout.preferredHeight: 46
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: planRow.st === "done" ? Colors.primary
                         : planRow.st === "failed" ? Colors.errorContainer
                         : planRow.st === "running" ? Colors.secondaryContainer
                         : Qt.alpha(Colors.secondaryContainer, 0)
                    border.width: planRow.st === "todo" ? 1 : 0
                    border.color: Colors.outlineVariant

                    Behavior on color {
                        ColorAnimation { duration: 200 }
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: planRow.st !== "running"
                        content: planRow.st === "done" ? "check" : planRow.st === "failed" ? "priority_high" : ""
                        iconSize: 18
                        customColor: planRow.st === "done" ? Colors.primaryText : Colors.errorContainerText
                    }

                    CustomCircularLoader {
                        anchors.centerIn: parent
                        visible: planRow.st === "running"
                        size: 20
                        trackWidth: 2.5
                        trackColor: "transparent"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    CustomText {
                        Layout.fillWidth: true
                        content: planRow.modelData.label
                        size: 14
                        weight: 400
                        customColor: planRow.st === "todo" && root.phase !== "idle" ? Colors.surfaceVariantText : Colors.surfaceText
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: planRow.modelData.sub
                        size: 12
                        weight: 400
                        customColor: Colors.outline
                    }
                }

                CustomText {
                    content: planRow.st === "done" ? "done" : planRow.modelData.secs >= 60 ? Math.round(planRow.modelData.secs / 60) + " min" : planRow.modelData.secs + " s"
                    size: 12
                    weight: 400
                    customColor: Colors.outline
                }
            }
        }

        M3WavyProgressBar {
            Layout.fillWidth: true
            Layout.preferredHeight: 12
            Layout.topMargin: 8
            visible: root.phase !== "idle"
            progress: root.setup.plan.length > 0 ? root.doneCount / root.setup.plan.length : 0
            indeterminate: false
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.runner.waitingForAnswer || root.phase === "failed"
            Layout.fillWidth: true
            Layout.topMargin: 10
            implicitHeight: failCol.implicitHeight + 24
            radius: 16
            color: Colors.errorContainer

            ColumnLayout {
                id: failCol

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 6

                CustomText {
                    content: root.runner.waitingForAnswer ? "This step failed" : root.setup.updateMode ? "Update stopped" : "Setup stopped"
                    size: 14
                    weight: 500
                    customColor: Colors.errorContainerText
                }

                CustomText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    maximumLineCount: 3
                    content: (root.runner.waitingForAnswer ? root.runner.failedCommand : root.pullError !== "" ? root.pullError : root.runner.fatal).split(root.setup.home).join("~")
                    size: 12
                    weight: 400
                    customColor: Colors.errorContainerText
                }

                RowLayout {
                    visible: root.runner.waitingForAnswer
                    spacing: 6

                    M3Button {
                        size: "xsmall"
                        variant: "filled"
                        label: "Retry"
                        onClicked: root.runner.answer("r")
                    }

                    M3Button {
                        size: "xsmall"
                        variant: "tonal"
                        label: "Skip"
                        onClicked: root.runner.answer("i")
                    }

                    M3Button {
                        size: "xsmall"
                        variant: "text"
                        label: "Stop"
                        onClicked: root.runner.answer("e")
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        CustomText {
            visible: root.phase === "done" && root.setup.installMode
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            content: "Log out and back in once so the new groups and shell variables apply."
            size: 12
            weight: 400
            customColor: Colors.surfaceVariantText
        }

        CustomText {
            visible: root.phase === "done" && root.setup.updateMode
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            content: "Nebula restarted on the new version."
            size: 12
            weight: 400
            customColor: Colors.surfaceVariantText
        }

        CustomText {
            visible: root.runner.warnings.length > 0 && root.phase !== "idle"
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            horizontalAlignment: Text.AlignHCenter
            content: root.runner.warnings.length + (root.runner.warnings.length === 1 ? " warning" : " warnings") + " in the details"
            size: 12
            weight: 400
            customColor: Colors.tertiary
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            M3Button {
                visible: root.phase !== "idle"
                variant: "tonal"
                size: "medium"
                icon: "terminal"
                label: root.showLog ? "Hide details" : "Details"
                onClicked: root.toggleLog()
            }

            M3Button {
                Layout.fillWidth: true
                visible: root.phase === "idle" || root.phase === "done" || root.phase === "failed"
                variant: "filled"
                size: "medium"
                icon: root.phase !== "idle" ? "close" : root.setup.updateMode && root.setup.updReady && !root.setup.canUpdate ? "close"
                    : root.setup.installMode || root.setup.updateMode ? "download" : "check"
                label: root.phase !== "idle" ? "Close" : root.setup.updateMode ? (root.setup.updReady && !root.setup.canUpdate ? "Close" : "Update")
                    : root.setup.installMode ? "Install" : "Apply"
                enabledButton: root.phase !== "idle" || root.setup.ready || (root.setup.updateMode && root.setup.updReady)
                onClicked: root.phase === "idle" && root.setup.ready ? root.install() : root.close()
            }
        }

        CustomText {
            visible: root.phase === "idle" && root.setup.needsPassword && (!root.setup.updateMode || root.setup.canUpdate)
            Layout.fillWidth: true
            Layout.topMargin: 6
            horizontalAlignment: Text.AlignHCenter
            content: root.setup.updateMode ? "Asks for your password once, for pacman and the plugin build" : "Asks for your password once, before packages"
            size: 12
            weight: 400
            customColor: Colors.outline
        }
    }
}
