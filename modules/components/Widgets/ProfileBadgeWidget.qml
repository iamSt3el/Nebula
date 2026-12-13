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

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 14
            anchors.leftMargin: parent.pad
            anchors.rightMargin: parent.pad
            anchors.bottomMargin: parent.pad
            spacing: 0

            ProfileShapeAvatar {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 120
                Layout.preferredHeight: 120
                shape: "cookie9"
            }

            CustomText {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: parent.width
                Layout.topMargin: 12
                content: ServiceProfile.name
                size: 28
                weight: 400
                family: SettingsConfig.general.displayFont ?? "Titan One"
                renderType: Text.QtRendering
                elide: Text.ElideRight
            }

            CustomText {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 2
                content: "@" + ServiceProfile.user
                size: 12
                weight: 600
                customColor: Colors.surfaceVariantText
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10
                spacing: 6

                Repeater {
                    model: [ServiceProfile.osShort, ServiceProfile.desktop]

                    delegate: Rectangle {
                        id: chip
                        required property string modelData
                        implicitWidth: chipText.implicitWidth + 20
                        implicitHeight: 24
                        radius: 12
                        color: Colors.secondaryContainer

                        CustomText {
                            id: chipText
                            anchors.centerIn: parent
                            content: chip.modelData
                            size: 11
                            weight: 600
                            customColor: Colors.secondaryContainerText
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            ProfileFacts {
                Layout.fillWidth: true
                valueSize: 13
                facts: [{ v: ServiceProfile.packages > 0 ? String(ServiceProfile.packages) : "—", k: "packages" },
                        { v: ServiceProfile.sinceText, k: "since" }]
            }
        }
    }
}
