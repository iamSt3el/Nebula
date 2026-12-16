import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: sectionChip

    required property var modelData
    required property int index
    property bool on: false
    property Item flick: null
    signal chosen(int index)

    implicitWidth: sectionRow.implicitWidth + 24
    implicitHeight: 32
    radius: 16
    color: sectionChip.on ? Colors.secondaryContainer
        : sectionArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    Behavior on color { EffectsColorAnim {} }

    RowLayout {
        id: sectionRow
        anchors.centerIn: parent
        spacing: 6

        MaterialIconSymbol {
            content: sectionChip.modelData.icon ?? "widgets"
            iconSize: 15
            customColor: sectionChip.on ? Colors.secondaryContainerText : Colors.outline
        }

        CustomText {
            content: sectionChip.modelData.section
            size: 12
            weight: sectionChip.on ? 700 : 500
            customColor: sectionChip.on ? Colors.secondaryContainerText : Colors.surfaceText
        }
    }

    MouseArea {
        id: sectionArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onWheel: event => {
            if (sectionChip.flick)
                sectionChip.flick.scroll(event)
            event.accepted = true
        }
        onClicked: sectionChip.chosen(sectionChip.index)
    }
}
