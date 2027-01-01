import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup
    property string picture: ""

    signal picked(bool on)

    CustomText {
        id: title
        content: "Use Nebula's login screen?"
        size: 22
        weight: 600
    }

    RoundedImage {
        id: view

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 16
            bottom: note.top
            bottomMargin: 12
        }
        radius: 24
        source: root.picture
        sourceSize: Qt.size(1040, 0)
    }

    Column {
        anchors.centerIn: view
        spacing: 12

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.horizontalCenter: parent.horizontalCenter
            width: time.implicitWidth + 44
            height: 72
            radius: 36
            color: Colors.surfaceContainer

            CustomText {
                id: time
                anchors.centerIn: parent
                content: Qt.formatTime(new Date(), "HH:mm")
                family: SettingsConfig.general.displayFont ?? "Titan One"
                renderType: Text.QtRendering
                size: 42
                weight: 400
                customColor: Colors.primary
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.horizontalCenter: parent.horizontalCenter
            width: who.implicitWidth + 36
            height: 36
            radius: 18
            color: Colors.surfaceContainer

            Row {
                id: who

                anchors.centerIn: parent
                spacing: 8

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "lock"
                    iconSize: 18
                    fill: 1
                    customColor: Colors.primary
                }

                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: SettingsConfig.loginName
                    size: 14
                    weight: 500
                }
            }
        }
    }

    CustomText {
        id: note

        anchors {
            left: parent.left
            right: parent.right
            bottom: buttons.top
            bottomMargin: 14
        }
        content: root.setup.otherDm ? "It takes the place of " + root.setup.dmName + " the next time you start the computer."
                                    : "You'll see it the next time you start the computer."
        size: 14
        weight: 400
        customColor: Colors.surfaceVariantText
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
            variant: root.setup.otherDm ? "tonal" : "filled"
            label: "Use it"
            onClicked: root.picked(true)
        }

        M3Button {
            width: (buttons.width - 12) / 2
            size: "medium"
            variant: root.setup.otherDm ? "filled" : "tonal"
            label: root.setup.otherDm ? "Keep " + root.setup.dmName : "No thanks"
            onClicked: root.picked(false)
        }
    }
}
