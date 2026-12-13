import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property bool selected: false

    signal clicked

    implicitHeight: 32
    implicitWidth: row.implicitWidth + 22
    radius: 8
    color: root.selected ? Colors.secondaryContainer : Qt.alpha(Colors.secondaryContainer, 0)
    border.width: root.selected ? 0 : 1
    border.color: Colors.outlineVariant
    opacity: root.enabled ? 1 : 0.55

    Behavior on color {
        ColorAnimation { duration: 160 }
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: 6

        MaterialIconSymbol {
            content: root.selected ? "check" : root.icon
            iconSize: 18
            customColor: root.selected ? Colors.secondaryContainerText : Colors.surfaceVariantText
        }

        CustomText {
            content: root.label
            size: 13
            weight: 500
            customColor: root.selected ? Colors.secondaryContainerText : Colors.surfaceVariantText
        }
    }

    RippleEffect {
        anchors.fill: parent
        radius: 8
        onClicked: root.clicked()
    }
}
