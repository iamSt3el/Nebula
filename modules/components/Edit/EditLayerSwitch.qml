pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    id: sw
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    property bool wide: false
    signal again

    readonly property var layers: [
        { value: "edges",     label: "Edges",     icon: "dock_to_left" },
        { value: "desktop",   label: "Desktop",   icon: "widgets" }
    ]

    implicitHeight: 44
    implicitWidth: layerRow.implicitWidth + 6
    radius: 22
    color: Colors.surfaceContainerLow

    Row {
        id: layerRow
        anchors.centerIn: parent
        spacing: 2

        Repeater {
            model: sw.layers

            delegate: Rectangle {
                id: seg
                required property var modelData
                required property int index
                readonly property bool on: GlobalStates.editLayer === seg.modelData.value
                width: sw.wide ? (sw.width - 8) / 2 : segRow.implicitWidth + 26
                height: 38
                radius: segArea.pressed ? 12 : 19
                color: seg.on ? Colors.primary
                    : segArea.containsMouse ? Qt.alpha(Colors.surfaceText, 0.08) : "transparent"
                Behavior on color { EffectsColorAnim { speed: "fast" } }
                Behavior on radius { SpatialAnim { speed: "fast" } }

                RowLayout {
                    id: segRow
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialIconSymbol {
                        content: seg.modelData.icon
                        iconSize: 17
                        customColor: seg.on ? Colors.primaryText : Colors.surfaceVariantText
                    }

                    CustomText {
                        content: seg.modelData.label
                        size: 13
                        weight: seg.on ? 700 : 500
                        customColor: seg.on ? Colors.primaryText : Colors.surfaceText
                    }
                }

                MouseArea {
                    id: segArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (seg.on)
                            sw.again()
                        else
                            GlobalStates.editLayer = seg.modelData.value
                    }
                }

                CustomToolTip {
                    content: (seg.index === 0 ? "Edit the bar and dock" : "Edit desktop widgets") + " · key " + (seg.index + 1)
                    visible: segArea.containsMouse && !seg.on
                }
            }
        }
    }
}
