import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup

    signal picked(string mode)

    readonly property var basics: ({ terminal: "Open kitty", close: "Close window", workspace: "Workspaces" })
    readonly property var panels: ({ overview: "All windows", clipboard: "Clipboard", settingOpen: "Settings" })

    readonly property var columns: [
        Object.keys(root.basics).map(id => {
            const hit = root.setup.basicRows.find(r => r.id === id)
            return hit ? { key: hit.first.replace("#", "1–0"), does: root.basics[id] } : null
        }).filter(r => r !== null),
        Object.keys(root.panels).map(a => {
            const hit = root.setup.defaults.find(d => d.action === a)
            return hit ? { key: hit.key, does: root.panels[a] } : null
        }).filter(r => r !== null)
    ]

    readonly property var choices: [
        { mode: "nebula", name: "Nebula's", sub: "The ones in your Hyprland config are paused, not deleted" },
        { mode: "both", name: "Both", sub: "Yours stay, and Nebula's go on keys you don't use" },
        { mode: "mine", name: "Only mine", sub: root.setup.keysInConfig ? "Your Hyprland config already has Nebula's" : "Nebula adds none" }
    ]

    CustomText {
        id: title
        content: "Which shortcuts do you want?"
        size: 22
        weight: 600
    }

    Rectangle {
        id: preview

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 12
        }
        height: 120
        radius: 24
        color: Colors.surfaceContainerHighest

        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

        Row {
            id: pair

            anchors {
                fill: parent
                leftMargin: 18
                rightMargin: 14
                topMargin: 12
            }
            spacing: 12

            Repeater {
                model: root.columns

                Column {
                    id: side

                    required property var modelData
                    width: (pair.width - pair.spacing) / 2
                    spacing: 6

                    Repeater {
                        model: side.modelData

                        Item {
                            id: line

                            required property var modelData
                            width: side.width
                            height: 28

                            Row {
                                id: caps

                                spacing: 4

                                Repeater {
                                    model: ServiceKeybinds.keyParts(line.modelData.key)

                                    Rectangle {
                                        id: cap

                                        required property string modelData
                                        width: Math.max(28, letter.implicitWidth + 18)
                                        height: 28
                                        radius: 10
                                        color: Colors.surfaceContainer

                                        CustomText {
                                            id: letter
                                            anchors.centerIn: parent
                                            content: cap.modelData
                                            size: 13
                                            weight: 500
                                        }
                                    }
                                }
                            }

                            CustomText {
                                anchors {
                                    left: caps.right
                                    leftMargin: 10
                                    right: parent.right
                                    verticalCenter: caps.verticalCenter
                                }
                                content: line.modelData.does
                                size: 14
                                weight: 400
                            }
                        }
                    }
                }
            }
        }
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        spacing: 4

        Repeater {
            model: root.choices

            Rectangle {
                id: choice

                required property var modelData
                required property int index
                readonly property bool chosen: root.setup.keys === choice.modelData.mode
                readonly property color ink: choice.chosen ? Colors.primaryText : Colors.surfaceText

                width: parent.width
                height: 52
                topLeftRadius: choice.index === 0 ? 20 : 6
                topRightRadius: topLeftRadius
                bottomLeftRadius: choice.index === root.choices.length - 1 ? 20 : 6
                bottomRightRadius: bottomLeftRadius
                color: choice.chosen ? Colors.primary : Colors.surfaceContainerHighest

                Behavior on color { ColorAnimation { duration: Colors.shifting ? Colors.shiftMs : 200; easing.type: Easing.OutCubic } }

                RippleEffect {
                    anchors.fill: parent
                    radius: 20
                    onClicked: root.picked(choice.modelData.mode)
                }

                Column {
                    anchors {
                        left: parent.left
                        leftMargin: 18
                        right: go.left
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 1

                    CustomText {
                        width: parent.width
                        content: choice.modelData.name
                        size: 15
                        weight: 600
                        customColor: choice.ink
                    }

                    CustomText {
                        width: parent.width
                        content: choice.modelData.sub
                        size: 13
                        weight: 400
                        customColor: choice.chosen ? Colors.primaryText : Colors.surfaceVariantText
                    }
                }

                MaterialIconSymbol {
                    id: go

                    anchors {
                        right: parent.right
                        rightMargin: 16
                        verticalCenter: parent.verticalCenter
                    }
                    content: "arrow_forward"
                    iconSize: 20
                    customColor: choice.ink
                }
            }
        }
    }
}
