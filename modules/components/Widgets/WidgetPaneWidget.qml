import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host

    mode: "widget"
    radius: 26
    implicitWidth: toolRow.implicitWidth + 12
    implicitHeight: 52

    RowLayout {
        id: toolRow
        anchors.centerIn: parent
        spacing: 2

        EditPill {
            box: 40
            icon: "arrow_back"
            tip: "Back · Esc"
            onClicked: GlobalStates.widgetSettingsKey = ""
        }

        Rectangle {
            id: styleButton
            implicitHeight: 40
            implicitWidth: styleRow.implicitWidth + 22
            radius: styleArea.pressed ? 12 : 20
            color: styleArea.containsMouse && pane.host.hasStyles ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
            Behavior on color { EffectsColorAnim { speed: "fast" } }
            Behavior on radius { SpatialAnim { speed: "fast" } }

            RowLayout {
                id: styleRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: Colors.primaryContainer

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: (pane.host.family && pane.host.family.icon) ? pane.host.family.icon : "widgets"
                        iconSize: 15
                        customColor: Colors.primaryContainerText
                    }
                }

                CustomText {
                    content: pane.host.selTitle
                    size: 13
                    weight: 600
                }

                MaterialIconSymbol {
                    visible: pane.host.hasStyles
                    content: "chevron_right"
                    iconSize: 18
                    customColor: Colors.surfaceVariantText
                }
            }

            MouseArea {
                id: styleArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: pane.host.hasStyles
                cursorShape: Qt.PointingHandCursor
                onClicked: pane.host.pop = "style"
            }

            CustomToolTip { content: "Pick a style"; visible: styleArea.containsMouse }
        }

        WidgetSizePresets {
            Layout.leftMargin: 4
            target: pane.host.target
            onPicked: (c, r) => pane.host.setSpan(c, r)
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            Layout.leftMargin: 6
            Layout.rightMargin: 4
            implicitWidth: 1
            implicitHeight: 24
            color: Colors.outlineVariant
        }

        EditPill {
            box: 40
            icon: pane.host.target !== null && pane.host.target.upright ? "crop_landscape" : "crop_portrait"
            visible: pane.host.target !== null && pane.host.target.turnable
            usable: !pane.host.locked && pane.host.target !== null && pane.host.target.canTurn
            tip: pane.host.target === null ? ""
                : !pane.host.target.canTurn ? "Square: same size both ways"
                : pane.host.target.portrait ? "Turn to landscape · T" : "Turn to portrait · T"
            onClicked: if (pane.host.target) pane.host.target.turn()
        }
        EditPill {
            box: 40
            icon: "tune"
            visible: pane.host.target !== null && pane.host.target.optionsComponent !== null
            tip: "Options · Enter"
            onClicked: pane.host.pop = "options"
        }
        EditPill {
            box: 40
            icon: "restart_alt"
            tip: "Back to its default size and spot"
            onClicked: if (pane.host.target) WidgetCatalog.resetLayout(pane.host.target.configKey)
        }
        EditPill {
            box: 40
            icon: pane.host.locked ? "lock" : "lock_open"
            lit: pane.host.locked
            tip: pane.host.locked ? "Unlock so it can move · L" : "Lock in place · L"
            onClicked: pane.host.toggleLock()
        }
        EditPill {
            box: 40
            icon: "delete"
            danger: true
            tip: "Remove · Del"
            onClicked: pane.host.removeSelected()
        }
    }
}
