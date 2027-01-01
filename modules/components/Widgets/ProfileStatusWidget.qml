import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root
    configKey: "profileStatus"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(915, 165)

    readonly property bool focusing: ServiceFocus.phase === "focus" || ServiceFocus.phase === "break"
    readonly property string mode: root.focusing ? "focus" : ServiceNotification.dnd ? "quiet" : "available"

    readonly property color tone: root.mode === "focus" ? Colors.primary
                                : root.mode === "quiet" ? Colors.secondaryContainer : Colors.tertiaryContainer
    readonly property color onTone: root.mode === "focus" ? Colors.primaryText
                                  : root.mode === "quiet" ? Colors.secondaryContainerText : Colors.tertiaryContainerText

    readonly property string label: root.mode === "focus" ? (ServiceFocus.onBreak ? "On a break" : "Focusing")
                                  : root.mode === "quiet" ? "Quiet" : "Available"

    readonly property string detail: {
        if (root.mode === "focus") {
            const left = ServiceFocus.running ? ServiceFocus.clock + " left" : "Paused at " + ServiceFocus.clock
            if (ServiceFocus.onBreak)
                return left + " · " + (ServiceFocus.longBreakNext ? "long break" : "short break")
                     + " after session " + ((ServiceFocus.done - 1) % ServiceFocus.rounds + 1)
            return left + " · session " + (ServiceFocus.sessionInRound + 1) + " of " + ServiceFocus.rounds
        }
        if (root.mode === "quiet")
            return "Notifications are muted"
        if (ServiceProfile.liveApp !== "")
            return "In " + ServiceProfile.appName(ServiceProfile.liveApp) + " · " + ServiceProfile.span(ServiceProfile.liveAppMs) + " today"
        return "On the desktop"
    }

    readonly property bool stacked: root.compact && root.rows > 2

    function setMode(m) {
        if (m === "focus") {
            if (!root.focusing)
                ServiceFocus.startFocus()
            return
        }
        if (root.focusing)
            ServiceFocus.stop()
        ServiceNotification.setDnd(m === "quiet")
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            spacing: root.px(12)

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(root.compact ? 12 : 14)

                Item {
                    implicitWidth: root.px(48)
                    implicitHeight: root.px(48)

                    ProfileShapeAvatar {
                        anchors.fill: parent
                        shape: "cookie6"
                    }

                    Item {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: root.px(-6)
                        width: root.px(22)
                        height: root.px(22)

                        MaterialShapes.ShapeCanvas {
                            anchors.fill: parent
                            roundedPolygon: ShapeLibrary.get("cookie4")
                            color: root.mode === "focus" ? Colors.primary
                                 : root.mode === "quiet" ? Colors.outline : Colors.tertiary
                            Behavior on color { EffectsColorAnim {} }
                        }

                        MaterialIconSymbol {
                            anchors.centerIn: parent
                            content: root.mode === "focus" ? "timer" : root.mode === "quiet" ? "do_not_disturb_on" : "check"
                            iconSize: root.px(13)
                            fill: 1
                            customColor: root.mode === "focus" ? Colors.primaryText
                                       : root.mode === "quiet" ? Colors.surface : Colors.tertiaryText
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    CustomText {
                        Layout.fillWidth: true
                        content: root.label
                        size: root.px(root.compact ? 17 : 24)
                        weight: 400
                        family: SettingsConfig.general?.displayFont || "Titan One"
                        renderType: Text.QtRendering
                        elide: Text.ElideRight
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: root.detail
                        size: root.px(11)
                        weight: 600
                        customColor: Colors.surfaceVariantText
                        elide: Text.ElideRight
                    }
                }
            }

            Item { Layout.fillHeight: true }

            Item {
                Layout.fillWidth: true
                implicitHeight: root.px(root.stacked ? 126 : 40)

                GridLayout {
                    anchors.fill: parent
                    columns: root.stacked ? 1 : 3
                    columnSpacing: root.px(3)
                    rowSpacing: root.px(3)

                    Repeater {
                        model: [{ id: "available", icon: "check", text: "Available" },
                                { id: "focus", icon: "timer", text: "Focus" },
                                { id: "quiet", icon: "do_not_disturb_on", text: "Quiet" }]

                        delegate: Rectangle {
                            id: seg
                            required property var modelData
                            required property int index
                            readonly property bool on: root.mode === seg.modelData.id
                            readonly property real full: height / 2
                            readonly property real tight: root.px(8)
                            readonly property real startR: seg.on || seg.index === 0 ? seg.full : seg.tight
                            readonly property real endR: seg.on || seg.index === 2 ? seg.full : seg.tight
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            topLeftRadius: seg.startR
                            bottomLeftRadius: root.stacked ? seg.endR : seg.startR
                            topRightRadius: root.stacked ? seg.startR : seg.endR
                            bottomRightRadius: seg.endR
                            color: seg.on ? root.tone : segMouse.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                            Behavior on color { EffectsColorAnim {} }
                            Behavior on topLeftRadius { SpatialAnim { speed: "fast" } }
                            Behavior on topRightRadius { SpatialAnim { speed: "fast" } }
                            Behavior on bottomLeftRadius { SpatialAnim { speed: "fast" } }
                            Behavior on bottomRightRadius { SpatialAnim { speed: "fast" } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: root.px(5)

                                MaterialIconSymbol {
                                    content: seg.modelData.icon
                                    iconSize: root.px(15)
                                    fill: seg.on ? 1 : 0
                                    customColor: seg.on ? root.onTone : Colors.surfaceVariantText
                                }

                                CustomText {
                                    visible: !root.compact || root.stacked
                                    content: seg.modelData.text
                                    size: root.px(12)
                                    weight: seg.on ? 800 : 700
                                    customColor: seg.on ? root.onTone : Colors.surfaceVariantText
                                }
                            }

                            MouseArea {
                                id: segMouse
                                anchors.fill: parent
                                enabled: !root.preview
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setMode(seg.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
