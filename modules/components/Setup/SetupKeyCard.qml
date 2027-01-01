import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: card

    property string title: ""
    property var rows: []
    property bool on: false
    property bool added: false

    signal toggled(bool on)

    readonly property color ink: card.on ? Colors.secondaryContainerText : Colors.surfaceText

    radius: 24
    color: card.on ? Colors.secondaryContainer : Colors.surfaceContainerHighest

    Behavior on color { ColorAnimation { duration: Colors.shifting ? Colors.shiftMs : 200; easing.type: Easing.OutCubic } }

    RippleEffect {
        anchors.fill: parent
        radius: card.radius
        enabled: !card.added
        onClicked: card.toggled(!card.on)
    }

    CustomText {
        id: name

        anchors {
            left: parent.left
            leftMargin: 18
            verticalCenter: knob.verticalCenter
        }
        content: card.title
        size: 17
        weight: 600
        customColor: card.ink
    }

    CustomToogle {
        id: knob

        anchors {
            right: parent.right
            top: parent.top
            rightMargin: 16
            topMargin: 14
        }
        visible: !card.added
        width: 46
        height: 28
        isToggleOn: card.on
        showIcons: false
        onToggled: on => card.toggled(on)
    }

    CustomText {
        anchors {
            right: knob.right
            verticalCenter: knob.verticalCenter
        }
        visible: card.added
        content: "Added"
        size: 13
        weight: 500
        customColor: card.ink
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            top: knob.bottom
            leftMargin: 18
            rightMargin: 16
            topMargin: 10
        }
        spacing: 6

        Repeater {
            model: card.rows

            Item {
                id: line

                required property var modelData
                width: parent.width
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
                            color: card.on ? Qt.alpha(Colors.secondaryContainerText, 0.14) : Colors.surfaceContainer

                            CustomText {
                                id: letter
                                anchors.centerIn: parent
                                content: cap.modelData
                                size: 13
                                weight: 500
                                customColor: card.ink
                            }
                        }
                    }
                }

                CustomText {
                    anchors {
                        left: caps.right
                        leftMargin: 10
                        right: mark.left
                        rightMargin: 4
                        verticalCenter: caps.verticalCenter
                    }
                    content: line.modelData.does
                    size: 14
                    weight: 400
                    customColor: card.ink
                }

                MaterialIconSymbol {
                    id: mark
                    anchors {
                        right: parent.right
                        verticalCenter: caps.verticalCenter
                    }
                    content: line.modelData.mark
                    iconSize: 18
                    customColor: line.modelData.mark === "error" ? Colors.tertiary : card.ink
                }
            }
        }
    }
}
