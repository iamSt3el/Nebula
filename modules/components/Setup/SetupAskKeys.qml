import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup

    signal picked(bool on)

    readonly property int clashes: root.setup.conflicts.length
    readonly property var wanted: ({ overview: "See every window", wallpaperLauncher: "Change the wallpaper", clipboard: "Clipboard history", settingOpen: "Settings" })
    readonly property var rows: Object.keys(root.wanted).map(a => {
        const hit = root.setup.defaults.find(d => d.action === a)
        return hit ? { caps: root.caps(hit.key), does: root.wanted[a], taken: root.setup.conflicts.some(c => c.ours === a) } : null
    }).filter(r => r !== null)

    function caps(key) {
        const names = ({ SUPER: "Super", CTRL: "Ctrl", SHIFT: "Shift", ALT: "Alt", RETURN: "Enter", grave: "`" })
        return key.split("+").map(k => names[k.trim()] ?? k.trim())
    }

    CustomText {
        id: title
        content: "Add Nebula's shortcuts?"
        size: 22
        weight: 600
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 20
        }
        spacing: 12

        Repeater {
            model: root.rows

            Row {
                id: line

                required property var modelData
                height: 36
                spacing: 8

                Repeater {
                    model: line.modelData.caps

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        required property string modelData
                        width: Math.max(36, cap.implicitWidth + 24)
                        height: 36
                        radius: 12
                        color: Colors.surfaceContainerHighest

                        CustomText {
                            id: cap
                            anchors.centerIn: parent
                            content: parent.modelData
                            size: 14
                            weight: 500
                        }
                    }
                }

                CustomText {
                    leftPadding: 8
                    height: 36
                    content: line.modelData.does
                    size: 16
                    weight: 400
                }

                CustomText {
                    visible: line.modelData.taken
                    height: 36
                    content: "already yours"
                    size: 13
                    weight: 400
                    customColor: Colors.tertiary
                }
            }
        }
    }

    CustomText {
        anchors {
            left: parent.left
            right: parent.right
            bottom: buttons.top
            bottomMargin: 16
        }
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        content: root.clashes === 0 ? "None of them clash with your own."
               : root.clashes === 1 ? "You already use one of Nebula's keys, and it would do both things."
               : "You already use " + root.clashes + " of Nebula's keys, and those would do both things."
        size: 14
        weight: 400
        customColor: root.clashes > 0 ? Colors.tertiary : Colors.surfaceVariantText
    }

    Row {
        id: buttons

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        spacing: 12

        M3Button {
            width: (buttons.width - 12) / 2
            size: "medium"
            variant: root.clashes > 0 ? "tonal" : "filled"
            label: "Add them"
            onClicked: root.picked(true)
        }

        M3Button {
            width: (buttons.width - 12) / 2
            size: "medium"
            variant: root.clashes > 0 ? "filled" : "tonal"
            label: "No thanks"
            onClicked: root.picked(false)
        }
    }
}
