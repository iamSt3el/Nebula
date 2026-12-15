import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "profileRings"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(585, 620)

    readonly property real screenGoal: 4 * 3600000
    readonly property int commitGoal: 5
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property var goals: [
        { label: "screen of 4 h", frac: ServiceProfile.screenMs / root.screenGoal,
          value: ServiceProfile.span(ServiceProfile.screenMs) },
        { label: "commits of " + root.commitGoal, frac: ServiceProfile.commitsToday / root.commitGoal,
          value: String(ServiceProfile.commitsToday) },
        { label: "focus of " + ServiceFocus.rounds, frac: ServiceFocus.done / ServiceFocus.rounds,
          value: String(ServiceFocus.done) }
    ]

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            anchors.topMargin: 16
            anchors.bottomMargin: 16
            spacing: 6

            CustomText {
                content: "Today’s goals"
                size: 12
                weight: 600
                customColor: Colors.surfaceVariantText
            }

            Item { Layout.fillHeight: true }

            Row {
                id: goalsRow
                Layout.fillWidth: true

                Repeater {
                    model: root.goals

                    delegate: Column {
                        id: goal

                        required property var modelData
                        readonly property real frac: Math.max(0, Math.min(1, goal.modelData.frac))
                        readonly property bool done: goal.frac >= 1

                        width: goalsRow.width / root.goals.length
                        spacing: 5

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: goal.modelData.value
                            size: 18
                            weight: 400
                            family: root.display
                            renderType: Text.QtRendering
                        }

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            id: meter

                            readonly property real inset: 4

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 52
                            height: 76
                            radius: 26
                            color: Colors.surfaceContainerHighest

                            ClippingRectangle {
                                id: well
                                anchors.fill: parent
                                anchors.margins: meter.inset
                                radius: meter.radius - meter.inset
                                color: "transparent"

                                Rectangle {
                                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: well.height * goal.frac
                                    topLeftRadius: goal.done ? 0 : 8
                                    topRightRadius: goal.done ? 0 : 8
                                    color: Colors.primary

                                    Behavior on height { SpatialAnim { speed: "slow" } }
                                }

                                MaterialIconSymbol {
                                    anchors.centerIn: parent
                                    visible: goal.done
                                    content: "check"
                                    iconSize: 22
                                    customColor: Colors.primaryText
                                }
                            }
                        }

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: goal.modelData.label
                            size: 11
                            weight: 600
                            customColor: Colors.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
