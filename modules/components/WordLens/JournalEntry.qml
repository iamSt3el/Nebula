pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.settings
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: root

    property var entry: ({})
    property bool selected: false
    property bool practising: false
    property var result: null
    property bool confirmDelete: false

    signal picked
    signal practiceRequested
    signal practiceClosed
    signal deleteRequested

    readonly property int stage: root.entry.stage ?? 1
    readonly property bool isDue: (root.entry.due ?? 0) <= ServiceWords.nowSec

    function esc(s) {
        return String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function mark(sentence, word) {
        const s = root.esc(sentence)
        const w = String(word ?? "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
        if (w === "")
            return s
        return s.replace(new RegExp("(" + w + "[a-z]*)", "ig"), "<b><font color='" + Colors.primary + "'>$1</font></b>")
    }

    function focusInput() {
        input.forceActiveFocus()
    }

    implicitHeight: col.implicitHeight + 22
    height: implicitHeight
    radius: 18
    color: root.selected ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    border.width: root.selected ? 1.5 : 0
    border.color: Qt.alpha(Colors.primary, 0.6)

    Behavior on color { ColorAnimation { duration: M3Motion.effects.fastDuration } }

    RippleEffect {
        anchors.fill: parent
        radius: root.radius
        onClicked: root.picked()
    }

    Column {
        id: col
        x: 14
        y: 11
        width: parent.width - 28
        spacing: 6

        Item {
            width: parent.width
            height: 24

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: root.entry.w ?? ""
                    size: 15
                    weight: 600
                    customColor: root.selected ? Colors.primary : Colors.surfaceText
                }
                WordChip {
                    visible: (root.entry.pos ?? "") !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    label: root.entry.pos ?? ""
                    filled: true
                }
                CustomText {
                    visible: root.isDue
                    anchors.verticalCenter: parent.verticalCenter
                    content: "review"
                    size: 11
                    weight: 600
                    customColor: Colors.tertiary
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Repeater {
                    model: 3
                    delegate: Rectangle {
                        required property int index
                        width: 18
                        height: 5
                        radius: 3
                        color: index < root.stage ? Colors.primary : Colors.surfaceContainerLow
                    }
                }
            }
        }

        CustomText {
            visible: (root.entry.def ?? "") !== ""
            width: parent.width
            content: root.entry.def ?? ""
            wrapMode: Text.WordWrap
            maximumLineCount: root.selected ? 4 : 1
            elide: Text.ElideRight
            size: 12
            customColor: Colors.surfaceVariantText
        }

        Text {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: (root.entry.ctx ?? "") !== "" && (root.selected || (root.entry.def ?? "") === "")
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.StyledText
            font.family: Appearance.fontFamily
            font.pixelSize: 12
            font.italic: true
            color: Colors.surfaceVariantText
            text: "“" + root.mark(root.entry.ctx, root.entry.w) + "”"
        }

        Row {
            visible: root.selected && (root.entry.practice ?? "") !== "" && !root.practising
            width: parent.width
            spacing: 6
            MaterialIconSymbol {
                content: "check_circle"
                fill: 1
                iconSize: 15
                customColor: Colors.tertiary
            }
            Text {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: parent.width - 22
                wrapMode: Text.WordWrap
                textFormat: Text.StyledText
                font.family: Appearance.fontFamily
                font.pixelSize: 12
                color: Colors.surfaceText
                text: "Your sentence: " + root.mark(root.entry.practice, root.entry.w)
            }
        }

        Column {
            visible: root.selected && root.practising
            width: parent.width
            spacing: 6

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: parent.width
                height: Math.max(40, input.contentHeight + 20)
                radius: 12
                color: Colors.surfaceContainerLow
                border.width: input.activeFocus ? 1.5 : 0
                border.color: Colors.primary

                TextEdit {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: input
                    x: 12
                    y: 10
                    width: parent.width - 24
                    wrapMode: TextEdit.Wrap
                    font.family: Appearance.fontFamily
                    font.pixelSize: 13
                    color: Colors.surfaceText
                    selectionColor: Qt.alpha(Colors.primary, 0.35)
                    selectedTextColor: Colors.surfaceText
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (!(event.modifiers & Qt.ShiftModifier)) {
                                if (input.text.trim() !== "")
                                    ServiceWords.practice(root.entry.w, input.text.trim())
                                event.accepted = true
                            }
                        } else if (event.key === Qt.Key_Escape) {
                            root.practiceClosed()
                            event.accepted = true
                        }
                    }
                }

                CustomText {
                    visible: input.text === ""
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    content: "Use “" + (root.entry.w ?? "") + "” in your own sentence…"
                    size: 13
                    customColor: Colors.outline
                }
            }

            Row {
                spacing: 8
                visible: ServiceWords.practising
                CustomCircularLoader {
                    size: 18
                    trackWidth: 2
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "Checking your sentence…"
                    size: 12
                    customColor: Colors.surfaceVariantText
                }
            }

            Row {
                visible: !!root.result && !ServiceWords.practising
                width: parent.width
                spacing: 6
                MaterialIconSymbol {
                    content: root.result?.correct ? "check_circle" : "error"
                    fill: 1
                    iconSize: 16
                    customColor: root.result?.correct ? Colors.tertiary : Colors.error
                }
                CustomText {
                    width: parent.width - 24
                    content: root.result?.verdict ?? ""
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    size: 12
                    customColor: root.result?.correct ? Colors.tertiary : Colors.error
                }
            }

            CustomText {
                content: "Enter checks it · Shift+Enter new line · Esc cancel"
                size: 11
                customColor: Colors.outline
            }
        }

        Row {
            visible: root.selected && !root.practising
            spacing: 6

            M3Button {
                size: "xsmall"
                variant: "tonal"
                icon: "volume_up"
                iconFill: 1
                label: "Say"
                onClicked: ServiceWords.speak(root.entry.w)
            }
            M3Button {
                size: "xsmall"
                variant: "filled"
                icon: "edit_note"
                label: root.stage >= 3 ? "Practise again" : "Use it"
                onClicked: root.practiceRequested()
            }
            M3Button {
                size: "xsmall"
                variant: root.confirmDelete ? "filled" : "text"
                icon: "delete"
                label: root.confirmDelete ? "Press again to remove" : "Remove"
                onClicked: root.deleteRequested()
            }
        }
    }
}
