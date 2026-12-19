import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    readonly property var upd: root.setup.upd
    readonly property string newer: (root.upd.latestVersion ?? "") !== "" && root.upd.latestVersion !== root.upd.version ? root.upd.latestVersion : ""
    readonly property string problem: !root.setup.updReady ? ""
        : !root.upd.repo ? (root.upd.error ?? "This copy of Nebula doesn't follow GitHub.")
        : (root.upd.error ?? "") !== "" ? root.upd.error
        : root.upd.dirty && !root.setup.unfinished ? "Your Nebula folder has changes of its own (" + (root.upd.dir ?? "").split(root.setup.home).join("~") + "). Commit or stash them, then update again."
        : ""

    title: "What's new"
    note: !root.setup.updReady ? "Asking GitHub…"
        : root.setup.behind > 0 ? (root.newer !== "" ? (root.upd.version ?? "") + " → " + root.newer + " · " : "") + root.setup.behind + (root.setup.behind === 1 ? " change" : " changes")
        : ""

    RowLayout {
        visible: !root.setup.updReady
        Layout.fillWidth: true
        Layout.topMargin: 8
        Layout.bottomMargin: 8
        spacing: 10

        CustomCircularLoader {
            size: 20
            trackWidth: 2.5
            trackColor: "transparent"
        }

        CustomText {
            content: "Checking for a newer Nebula"
            size: 13
            weight: 400
            customColor: Colors.surfaceVariantText
        }
    }

    RowLayout {
        visible: root.setup.updReady && (root.problem !== "" || root.setup.behind === 0)
        Layout.fillWidth: true
        Layout.topMargin: 8
        Layout.bottomMargin: 8
        spacing: 12

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            Layout.alignment: Qt.AlignTop
            radius: 18
            color: root.problem !== "" ? Colors.errorContainer : Colors.primaryContainer

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.problem !== "" ? "priority_high" : root.setup.unfinished ? "restart_alt" : "check"
                iconSize: 20
                customColor: root.problem !== "" ? Colors.errorContainerText : Colors.primaryContainerText
            }
        }

        CustomText {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            content: root.problem !== "" ? root.problem
                : root.setup.unfinished ? "The last update didn't finish. Press Update to run the steps that are left."
                : "You're on the latest Nebula (" + (root.upd.version ?? "") + ", " + (root.upd.current ?? "") + ")."
            size: 13
            weight: 400
            customColor: Colors.surfaceText
        }
    }

    Repeater {
        model: root.setup.updReady && root.problem === "" ? (root.upd.changes ?? []) : []

        RowLayout {
            id: change

            required property var modelData
            required property int index

            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 12

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: change.index === 0 ? Colors.primary : Colors.outlineVariant
            }

            CustomText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                content: change.modelData.subject
                size: 13
                weight: 400
                elide: Text.ElideRight
            }

            CustomText {
                content: change.modelData.date
                size: 12
                weight: 400
                customColor: Colors.outline
            }
        }
    }
}
