import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup
    property bool finished: false

    readonly property var upd: root.setup.upd
    readonly property bool fresh: root.setup.updReady && root.problem === "" && root.setup.behind === 0
    readonly property string problem: !root.setup.updReady ? ""
        : !root.upd.repo ? (root.upd.error || "This copy of Nebula doesn't follow GitHub.")
        : (root.upd.error ?? "") !== "" ? root.upd.error
        : root.upd.dirty && !root.setup.unfinished ? "Your Nebula folder has changes of its own (" + (root.upd.dir ?? "").split(root.setup.home).join("~") + "). Commit or stash them, then update again."
        : ""

    CustomText {
        id: title
        width: parent.width
        content: !root.setup.updReady ? "Checking for a newer Nebula"
               : root.problem !== "" ? "It can't update yet"
               : root.setup.unfinished ? "The last update didn't finish"
               : root.fresh ? "Nothing new"
               : "What's new"
        size: 22
        weight: 600
        customColor: root.problem !== "" ? Colors.error : Colors.surfaceText
    }

    CustomCircularLoader {
        anchors.centerIn: parent
        visible: !root.setup.updReady
        size: 48
        trackWidth: 5
        trackColor: "transparent"
    }

    CustomText {
        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 12
        }
        visible: root.problem !== "" || root.fresh
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.2
        content: root.problem !== "" ? root.problem
               : root.setup.unfinished ? "Press Update to run the steps that are left."
               : "You have version " + (root.upd.version ?? "") + ", the same as GitHub."
        size: 16
        weight: 400
        customColor: Colors.surfaceVariantText
    }

    SmoothFlickable {
        id: news

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 14
            bottom: keep.top
            bottomMargin: 14
        }
        visible: root.setup.updReady && root.problem === "" && root.setup.behind > 0
        contentHeight: list.height

        Column {
            id: list

            width: news.width
            spacing: 14

            Repeater {
                model: root.upd.changes ?? []

                Item {
                    id: change

                    required property var modelData

                    width: list.width
                    height: what.height

                    Rectangle {
                        x: 2
                        y: 7
                        width: 8
                        height: 8
                        radius: 4
                        color: root.finished ? Colors.outline : Colors.primary
                    }

                    CustomText {
                        id: what

                        anchors {
                            left: parent.left
                            leftMargin: 24
                            right: when.left
                            rightMargin: 16
                        }
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        content: change.modelData.subject
                        size: 15
                        weight: 400
                    }

                    CustomText {
                        id: when

                        anchors.right: parent.right
                        y: 2
                        content: change.modelData.date
                        size: 13
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }
    }

    CustomText {
        id: keep

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        visible: root.setup.canUpdate
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.15
        content: "Your settings, layouts, wallpapers and your own hyprland.lua stay as they are."
        size: 14
        weight: 400
        customColor: Colors.surfaceVariantText
    }
}
