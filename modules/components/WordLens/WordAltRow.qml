pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.settings
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property var alt: ({})
    property int number: 1
    property bool selected: false

    signal picked
    signal swapped

    implicitHeight: Math.max(40, info.implicitHeight + 14)
    height: implicitHeight
    radius: 14
    color: root.selected ? Colors.surfaceContainerHigh : "transparent"
    border.width: root.selected ? 1.5 : 0
    border.color: Qt.alpha(Colors.primary, 0.7)

    Behavior on color { ColorAnimation { duration: M3Motion.effects.fastDuration } }

    CustomText {
        id: num
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        horizontalAlignment: Text.AlignHCenter
        content: String(root.number)
        size: 11
        weight: 500
        customColor: Colors.outline
    }

    Column {
        id: info
        anchors.left: num.right
        anchors.leftMargin: 10
        anchors.right: meter.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Row {
            spacing: 6
            CustomText {
                content: root.alt.w ?? ""
                size: 14
                weight: 600
                customColor: root.selected ? Colors.primary : Colors.surfaceText
            }
            CustomText {
                visible: root.alt.fit === true
                anchors.verticalCenter: parent.verticalCenter
                content: "fits"
                size: 10
                weight: 600
                customColor: Colors.tertiary
            }
        }
        CustomText {
            visible: (root.alt.def ?? "") !== ""
            width: parent.width
            content: root.alt.def ?? ""
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            size: 12
            customColor: Colors.surfaceVariantText
        }
    }

    Row {
        id: meter
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                width: 5
                height: 12
                radius: 2
                color: index < (root.alt.level ?? 3) ? Colors.tertiary : Colors.surfaceContainerHighest
            }
        }
    }

    RippleEffect {
        anchors.fill: parent
        radius: root.radius
        onClicked: root.selected ? root.swapped() : root.picked()
    }
}
