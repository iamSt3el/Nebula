import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: trayCard

    required property var modelData
    property Item flick: null
    signal chosen(var entry, size size)

    readonly property var entry: trayCard.modelData.entry
    readonly property bool active: WidgetCatalog.isActive(trayCard.entry)
    readonly property bool famOn: WidgetCatalog.familyOn(trayCard.entry)

    Layout.preferredWidth: 196
    Layout.fillHeight: true
    radius: 22
    color: cardArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    border.width: trayCard.active ? 1.5 : 0
    border.color: Qt.alpha(Colors.primary, 0.6)
    Behavior on color { EffectsColorAnim {} }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: cardThumb
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            clip: true
            color: Colors.surfaceContainerLow

            Loader {
                id: cardPreview
                sourceComponent: trayCard.entry.comp
                transformOrigin: Item.TopLeft
                scale: (item && item.implicitWidth > 0 && item.implicitHeight > 0)
                    ? Math.min((cardThumb.width - 12) / item.implicitWidth,
                               (cardThumb.height - 12) / item.implicitHeight, 1)
                    : 1
                x: (cardThumb.width - width * scale) / 2
                y: (cardThumb.height - height * scale) / 2
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                visible: trayCard.active || trayCard.famOn
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 6
                width: badgeText.implicitWidth + 14
                height: 20
                radius: 8
                color: Qt.alpha(Colors.surface, 0.85)

                CustomText {
                    id: badgeText
                    anchors.centerIn: parent
                    content: trayCard.active ? "On your desk" : "Swap style"
                    size: 10
                    weight: 700
                    customColor: Colors.primary
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            CustomText {
                Layout.fillWidth: true
                content: trayCard.entry.label
                size: 13
                weight: 600
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: trayCard.active ? Colors.primary : Colors.secondaryContainer

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: trayCard.active ? "check" : trayCard.famOn ? "swap_horiz" : "add"
                    iconSize: 16
                    customColor: trayCard.active ? Colors.primaryText : Colors.secondaryContainerText
                }
            }
        }
    }

    MouseArea {
        id: cardArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onWheel: event => {
            if (trayCard.flick)
                trayCard.flick.scroll(event)
            event.accepted = true
        }
        onClicked: {
            const size = (cardPreview.item && cardPreview.item.implicitWidth > 0)
                ? Qt.size(cardPreview.item.implicitWidth, cardPreview.item.implicitHeight)
                : WidgetCatalog.tileSize(trayCard.entry)
            trayCard.chosen(trayCard.entry, size)
        }
    }
}
