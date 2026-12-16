import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    property real maxWidth: 1180

    mode: "add"
    radius: 30
    implicitWidth: pane.maxWidth
    implicitHeight: 312

    onActiveChanged: if (pane.active) Qt.callLater(() => trayInput.forceActiveFocus())

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        anchors.topMargin: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            EditAddTabs {
                current: "widgets"
            }

            CustomText {
                Layout.fillWidth: true
                content: "click one to place it in the next free spot"
                size: 12
                weight: 400
                customColor: Colors.outline
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Layout.preferredWidth: 260
                implicitHeight: 40
                radius: 20
                color: Colors.surfaceContainerHigh
                border.width: 1
                border.color: trayInput.activeFocus ? Qt.alpha(Colors.primary, 0.7) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 8

                    MaterialIconSymbol {
                        content: "search"
                        iconSize: 16
                        customColor: Colors.outline
                    }

                    TextInput {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        id: trayInput
                        Layout.fillWidth: true
                        clip: true
                        text: pane.host.filter
                        font.family: SettingsConfig.general.defaultFont ?? "Rubik"
                        font.pixelSize: 13
                        font.weight: 500
                        color: Colors.surfaceText
                        selectionColor: Qt.alpha(Colors.primary, 0.4)
                        selectedTextColor: Colors.surfaceText
                        verticalAlignment: TextInput.AlignVCenter
                        onTextChanged: if (GlobalStates.editAddQuery !== trayInput.text) GlobalStates.editAddQuery = trayInput.text
                        onActiveFocusChanged: GlobalStates.widgetTextFocus = trayInput.activeFocus
                        Keys.onEscapePressed: {
                            if (trayInput.text !== "") {
                                trayInput.text = ""
                                return
                            }
                            trayInput.focus = false
                            pane.host.pop = ""
                        }

                        CustomText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: trayInput.text === "" && !trayInput.activeFocus
                            content: "Search parts, widgets and tiles"
                            size: 13
                            customColor: Colors.outline
                        }
                    }
                }
            }

            EditPill {
                box: 40
                icon: "close"
                tip: "Close · Esc"
                onClicked: pane.host.pop = ""
            }
        }

        WidgetGlideFlick {
            id: chipFlick
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            contentWidth: chipRow.implicitWidth
            contentHeight: 34
            stepPx: 100

            RowLayout {
                id: chipRow
                height: 34
                spacing: 6

                Repeater {
                    model: pane.host.sections

                    WidgetSectionChip {
                        on: !pane.host.searching && index === pane.host.sectionIndex
                        flick: chipFlick
                        onChosen: i => {
                            GlobalStates.editAddQuery = ""
                            GlobalStates.widgetSection = i
                        }
                    }
                }
            }
        }

        WidgetGlideFlick {
            id: stripFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: strip.implicitWidth
            contentHeight: height
            stepPx: 160

            RowLayout {
                id: strip
                height: stripFlick.height
                spacing: 12

                Repeater {
                    model: pane.visible ? pane.host.rows : []

                    WidgetTrayCard {
                        flick: stripFlick
                        onChosen: (entry, size) => pane.host.activate(entry, size)
                    }
                }

                Item {
                    Layout.preferredWidth: 260
                    Layout.fillHeight: true
                    visible: pane.host.rows.length === 0

                    CustomText {
                        anchors.centerIn: parent
                        content: "Nothing matches that"
                        size: 12
                        customColor: Colors.outline
                    }
                }
            }
        }
    }
}
