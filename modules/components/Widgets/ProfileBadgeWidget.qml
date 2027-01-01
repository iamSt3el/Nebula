import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "profileBadge"
    tile: WidgetSizes.tall
    defaultPos: Qt.point(100, 400)

    WidgetCard {
        anchors.fill: parent

        GridLayout {
            id: grid
            anchors.fill: parent
            anchors.topMargin: root.px(root.compact ? 14 : 18)
            anchors.leftMargin: parent.pad
            anchors.rightMargin: parent.pad
            anchors.bottomMargin: parent.pad
            columns: root.compact ? 1 : 2
            columnSpacing: root.px(14)
            rowSpacing: 0

            readonly property int edge: root.compact ? Qt.AlignHCenter : Qt.AlignLeft

            ProfileShapeAvatar {
                Layout.alignment: root.compact ? Qt.AlignHCenter : Qt.AlignVCenter
                Layout.preferredWidth: root.px(!root.compact ? 100 : root.rows > 2 ? 120 : 96)
                Layout.preferredHeight: Layout.preferredWidth
                shape: "cookie9"
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                CustomText {
                    Layout.fillWidth: true
                    horizontalAlignment: root.compact ? Text.AlignHCenter : Text.AlignLeft
                    Layout.topMargin: root.px(root.compact ? 12 : 0)
                    content: ServiceProfile.name
                    size: root.px(root.compact && root.rows < 3 ? 24 : 28)
                    weight: 400
                    family: SettingsConfig.general.displayFont ?? "Titan One"
                    renderType: Text.QtRendering
                    elide: Text.ElideRight
                }
                CustomText {
                    Layout.alignment: grid.edge
                    Layout.topMargin: root.px(2)
                    content: "@" + ServiceProfile.user
                    size: root.px(12)
                    weight: 600
                    customColor: Colors.surfaceVariantText
                }
                RowLayout {
                    visible: !root.compact || root.rows > 2
                    Layout.alignment: grid.edge
                    Layout.topMargin: root.px(10)
                    spacing: root.px(6)

                    Repeater {
                        model: [ServiceProfile.osShort, ServiceProfile.desktop]

                        delegate: Rectangle {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            id: chip
                            required property string modelData
                            implicitWidth: chipText.implicitWidth + root.px(20)
                            implicitHeight: root.px(24)
                            radius: root.px(12)
                            color: Colors.secondaryContainer

                            CustomText {
                                id: chipText
                                anchors.centerIn: parent
                                content: chip.modelData
                                size: root.px(11)
                                weight: 600
                                customColor: Colors.secondaryContainerText
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                ProfileFacts {
                    visible: !root.compact || root.rows > 2
                    Layout.fillWidth: true
                    k: root.k
                    valueSize: root.compact ? 13 : 12
                    facts: [{ v: ServiceProfile.packages > 0 ? String(ServiceProfile.packages) : "—", k: "packages" },
                            { v: ServiceProfile.sinceText, k: "since" }]
                }
            }
        }
    }
}
