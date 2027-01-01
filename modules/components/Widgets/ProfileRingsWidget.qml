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
        { label: root.compact ? "screen" : "screen of 4 h", frac: ServiceProfile.screenMs / root.screenGoal,
          value: ServiceProfile.span(ServiceProfile.screenMs) },
        { label: root.compact ? "commits" : "commits of " + root.commitGoal, frac: ServiceProfile.commitsToday / root.commitGoal,
          value: String(ServiceProfile.commitsToday) },
        { label: root.compact ? "focus" : "focus of " + ServiceFocus.rounds, frac: ServiceFocus.done / ServiceFocus.rounds,
          value: String(ServiceFocus.done) }
    ]

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            anchors.topMargin: root.px(16)
            anchors.bottomMargin: root.px(16)
            spacing: root.px(6)

            CustomText {
                content: "Today’s goals"
                size: root.px(12)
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
                        spacing: root.px(5)

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: goal.modelData.value
                            size: root.px(root.compact ? 14 : 18)
                            weight: 400
                            family: root.display
                            renderType: Text.QtRendering
                        }

                        Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            id: meter

                            readonly property real inset: root.px(4)

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.px(root.compact ? 44 : 52)
                            height: Math.max(root.px(72), root.height - root.px(128))
                            radius: width / 2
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
                                    topLeftRadius: root.px(goal.done ? 0 : 8)
                                    topRightRadius: root.px(goal.done ? 0 : 8)
                                    color: Colors.primary

                                    Behavior on height { SpatialAnim { speed: "slow" } }
                                }

                                MaterialIconSymbol {
                                    anchors.centerIn: parent
                                    visible: goal.done
                                    content: "check"
                                    iconSize: root.px(22)
                                    customColor: Colors.primaryText
                                }
                            }
                        }

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: goal.modelData.label
                            size: root.px(11)
                            weight: 600
                            customColor: Colors.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
