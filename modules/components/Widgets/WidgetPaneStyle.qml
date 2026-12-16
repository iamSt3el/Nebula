import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host

    mode: "style"
    radius: 24
    implicitWidth: 260
    implicitHeight: styleCol.implicitHeight + 20

    ColumnLayout {
        id: styleCol
        x: 10
        y: 10
        width: pane.implicitWidth - 20
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            spacing: 6

            EditPill {
                box: 34
                icon: "arrow_back"
                tip: "Back · Esc"
                onClicked: pane.host.pop = ""
            }
            CustomText {
                Layout.fillWidth: true
                content: pane.host.family ? pane.host.family.section : "Style"
                size: 14
                weight: 600
            }
        }

        Repeater {
            model: pane.host.hasStyles ? pane.host.family.items : []

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: styleRowItem
                required property var modelData
                readonly property bool on: WidgetCatalog.isActive(styleRowItem.modelData)
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 14
                color: styleRowItem.on ? Colors.secondaryContainer
                    : styleRowArea.containsMouse ? Qt.alpha(Colors.surfaceText, 0.08) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 10

                    CustomText {
                        Layout.fillWidth: true
                        content: styleRowItem.modelData.label
                        size: 13
                        weight: styleRowItem.on ? 700 : 500
                        customColor: styleRowItem.on ? Colors.secondaryContainerText : Colors.surfaceText
                    }

                    MaterialIconSymbol {
                        visible: styleRowItem.on
                        content: "check"
                        iconSize: 17
                        customColor: Colors.secondaryContainerText
                    }
                }

                MouseArea {
                    id: styleRowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        WidgetCatalog.selectStyle(styleRowItem.modelData)
                        GlobalStates.widgetSettingsKey = styleRowItem.modelData.key
                    }
                }
            }
        }
    }
}
