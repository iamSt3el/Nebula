import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    required property var entry
    property string stage: "plan"
    property string note: ""
    property string names: ""
    property bool open: false

    readonly property bool heading: root.entry.kind === "heading"
    readonly property bool opens: !root.heading && root.names !== ""
    readonly property bool waiting: root.stage === "wait" && root.note === ""
    readonly property bool trouble: root.stage === "missed" || root.stage === "failed"

    height: root.heading ? 36 : Math.max(50, words.height + 12) + more.height

    CustomText {
        anchors {
            left: parent.left
            bottom: parent.bottom
            bottomMargin: 6
        }
        visible: root.heading
        content: root.entry.label
        size: 14
        weight: 600
        customColor: Colors.primary
    }

    RippleEffect {
        anchors {
            fill: parent
            leftMargin: -10
            rightMargin: -10
        }
        visible: root.opens
        radius: 16
        onClicked: root.open = !root.open
    }

    Item {
        id: line

        width: parent.width
        height: Math.max(50, words.height + 12)
        visible: !root.heading
        opacity: root.waiting ? 0.6 : 1

        Behavior on opacity { EffectsAnim {} }

        MaterialIconSymbol {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            content: root.entry.icon ?? ""
            iconSize: 24
            customColor: Colors.primary
        }

        Column {
            id: words

            anchors {
                left: icon.right
                leftMargin: 14
                right: said.visible ? said.left : tail.left
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 1

            CustomText {
                width: parent.width
                content: root.entry.label
                size: 16
                weight: 500
                customColor: root.stage === "now" ? Colors.primary : Colors.surfaceText
            }

            CustomText {
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                lineHeight: 1.1
                content: root.entry.about ?? ""
                size: 13
                weight: 400
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            id: said

            anchors {
                right: tail.left
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            visible: content !== ""
            content: root.note
            size: 14
            weight: 400
            customColor: root.trouble ? Colors.error : Colors.surfaceVariantText
        }

        Item {
            id: tail

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            width: 24
            height: 24

            CustomCircularLoader {
                anchors.centerIn: parent
                visible: root.stage === "now"
                size: 22
                trackWidth: 3
                trackColor: "transparent"
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                visible: content !== ""
                content: root.stage === "done" || root.stage === "here" ? "check" : root.trouble ? "error" : root.stage === "plan" && root.opens ? "keyboard_arrow_down" : ""
                iconSize: 22
                rotation: root.stage === "plan" && root.open ? 180 : 0
                customColor: root.trouble ? Colors.error : root.stage === "done" ? Colors.primary : Colors.surfaceVariantText

                Behavior on rotation { SpatialAnim { speed: "fast" } }
            }
        }
    }

    Item {
        id: more

        anchors {
            top: line.bottom
            left: parent.left
            leftMargin: 38
            right: parent.right
            rightMargin: 34
        }
        height: root.opens && root.open ? list.height + 10 : 0
        clip: true

        Behavior on height { SpatialAnim { speed: "fast" } }

        CustomText {
            id: list

            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            lineHeight: 1.2
            content: root.names
            size: 14
            weight: 400
            customColor: root.trouble ? Colors.error : Colors.surfaceVariantText
        }
    }
}
