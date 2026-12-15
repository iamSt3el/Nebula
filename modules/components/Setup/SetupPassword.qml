import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property bool open: false
    property bool checking: false
    property string error: ""
    property string _pending: ""

    signal accepted(string password)

    function show() {
        root.error = ""
        field.text = ""
        root.open = true
        field.forceActiveFocus()
    }

    function submit() {
        if (root.checking || field.text === "")
            return
        root.error = ""
        root.checking = true
        root._pending = field.text
        check.running = true
    }

    color: Qt.alpha(Colors.scrim, root.open ? 0.55 : 0)
    visible: root.open || fade.running
    radius: 28

    Behavior on color {
        ColorAnimation { id: fade; duration: 200 }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {}
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.centerIn: parent
        width: 400
        implicitHeight: body.implicitHeight + 48
        radius: 28
        color: Colors.surfaceContainerHigh
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.94

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }
        Behavior on scale {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: body

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 24
            }
            spacing: 14

            MaterialIconSymbol {
                Layout.alignment: Qt.AlignHCenter
                content: "lock"
                iconSize: 28
                fill: 1
                customColor: Colors.primary
            }

            CustomText {
                Layout.alignment: Qt.AlignHCenter
                content: "Password needed"
                size: 24
                weight: 400
            }

            CustomText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                content: "pacman needs your password to install packages. Nebula hands it to sudo for this install only and deletes it when the install ends."
                size: 14
                weight: 400
                customColor: Colors.surfaceVariantText
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                CustomText {
                    Layout.leftMargin: 4
                    content: "Password for " + (Quickshell.env("USER") ?? "you")
                    size: 12
                    weight: 500
                    customColor: root.error !== "" ? Colors.error : Colors.primary
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    Layout.fillWidth: true
                    implicitHeight: 52
                    topLeftRadius: 4
                    topRightRadius: 4
                    color: Colors.surfaceContainerHighest

                    TextInput {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: field

                        anchors {
                            fill: parent
                            leftMargin: 14
                            rightMargin: 14
                        }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        font.family: "Rubik"
                        font.pixelSize: 16
                        color: Colors.surfaceText
                        selectionColor: Colors.primary
                        selectedTextColor: Colors.primaryText
                        enabled: !root.checking
                        clip: true
                        onAccepted: root.submit()
                        Keys.onEscapePressed: root.open = false
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: field.activeFocus ? 2 : 1
                        color: root.error !== "" ? Colors.error : field.activeFocus ? Colors.primary : Colors.outline
                    }
                }

                CustomText {
                    Layout.leftMargin: 4
                    Layout.fillWidth: true
                    visible: root.error !== ""
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    content: root.error
                    size: 12
                    weight: 400
                    customColor: Colors.error
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                CustomCircularLoader {
                    visible: root.checking
                    size: 24
                    trackWidth: 3
                }

                Item { Layout.fillWidth: true }

                M3Button {
                    variant: "text"
                    label: "Cancel"
                    enabledButton: !root.checking
                    onClicked: root.open = false
                }

                M3Button {
                    variant: "filled"
                    label: "Continue"
                    enabledButton: !root.checking && field.text !== ""
                    onClicked: root.submit()
                }
            }
        }
    }

    Process {
        id: check

        command: ["sudo", "-k", "-S", "-p", "", "true"]
        stdinEnabled: true

        onStarted: {
            check.write(root._pending + "\n")
            check.stdinEnabled = false
        }

        stderr: StdioCollector {
            id: checkErr
        }

        onExited: code => {
            root.checking = false
            const pw = root._pending
            root._pending = ""
            if (code === 0) {
                root.open = false
                field.text = ""
                root.accepted(pw)
                return
            }
            const msg = checkErr.text.trim()
            root.error = msg.indexOf("not in the sudoers") >= 0 || msg.indexOf("not allowed") >= 0
                ? "This user can't use sudo, so Nebula can't install packages."
                : "That password didn't work. Try again."
            field.text = ""
            field.forceActiveFocus()
        }
    }
}
