import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "phone"
    tile: WidgetSizes.small
    defaultPos: Qt.point(365, 385)

    readonly property bool near: root.preview || ServicePhone.ready
    readonly property int battery: root.preview ? 64 : ServicePhone.battery
    readonly property bool paired: root.preview || ServicePhone.paired
    readonly property bool charging: root.preview || ServicePhone.charging
    readonly property int notifs: root.preview ? 3 : ServicePhone.notifs
    readonly property string name: root.preview ? "POCO M3 Pro" : (ServicePhone.name || "Phone")
    readonly property bool known: root.near && root.battery >= 0
    readonly property bool low: root.known && root.battery <= 15
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    component GroupButton: Rectangle {
        id: gb
        property string icon: ""
        property string tip: ""
        property real startR: 6
        property real endR: 6
        signal activated
        Layout.fillWidth: true
        Layout.preferredHeight: root.px(40)
        topLeftRadius: gb.startR
        bottomLeftRadius: gb.startR
        topRightRadius: gb.endR
        bottomRightRadius: gb.endR
        color: gbArea.containsMouse && root.near ? Colors.surfaceContainerHighest : Colors.secondaryContainer
        opacity: root.near ? 1 : 0.45
        Behavior on color { EffectsColorAnim {} }
        MaterialIconSymbol {
            anchors.centerIn: parent
            content: gb.icon
            iconSize: root.px(20)
            customColor: Colors.secondaryContainerText
        }
        MouseArea {
            id: gbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.near && !root.preview
            cursorShape: Qt.PointingHandCursor
            onClicked: gb.activated()
        }
        CustomToolTip { content: gb.tip; visible: gbArea.containsMouse }
    }

    readonly property bool stacked: root.compact && root.rows > 2

    WidgetCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: parent.pad
            spacing: root.px(10)

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: root.stacked ? 1 : 2
                columnSpacing: root.px(14)
                rowSpacing: root.px(12)

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: body
                    Layout.preferredWidth: root.px(root.stacked ? 74 : 58)
                    Layout.preferredHeight: root.stacked ? root.px(118) : Math.min(root.px(100), parent.height)
                    Layout.alignment: Qt.AlignCenter
                    radius: root.px(18)
                    color: Colors.surfaceContainerHighest

                    readonly property real inset: root.px(4)
                    readonly property real innerH: body.height - body.inset * 2
                    readonly property real level: root.known ? Math.max(0, Math.min(1, root.battery / 100)) : 0

                    Rectangle {
                        id: phoneBatteryFill
                        x: body.inset
                        width: body.width - body.inset * 2
                        height: body.innerH * body.level
                        y: body.height - body.inset - height
                        visible: height > 0.5
                        readonly property real r: body.radius - body.inset
                        bottomLeftRadius: r
                        bottomRightRadius: r
                        topLeftRadius: Math.max(0, Math.min(r, r - (body.innerH - height)))
                        topRightRadius: topLeftRadius
                        color: root.low ? Colors.error : Colors.primary
                        Behavior on height { SpatialAnim { speed: "slow" } }
                        Behavior on color { EffectsColorAnim {} }
                    }

                    Shape {
                        id: wave
                        x: body.inset
                        y: phoneBatteryFill.y - root.px(4)
                        width: body.width - body.inset * 2
                        height: root.px(5)
                        visible: phoneBatteryFill.height > body.innerH * 0.12 && phoneBatteryFill.height < body.innerH * 0.9
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: phoneBatteryFill.color

                            PathPolyline {
                                path: {
                                    const pts = [Qt.point(0, wave.height)]
                                    for (let i = 0; i <= 50; i++)
                                        pts.push(Qt.point(wave.width * i / 50, 2 - 2 * Math.sin(i / 50 * Math.PI * 4)))
                                    pts.push(Qt.point(wave.width, wave.height))
                                    pts.push(Qt.point(0, wave.height))
                                    return pts
                                }
                            }
                        }
                    }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.px(7)
                        width: root.px(16)
                        height: root.px(4)
                        radius: root.px(2)
                        color: Colors.outlineVariant
                    }

                    MaterialIconSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.px(10)
                        visible: !root.known || root.charging
                        content: !root.known ? (root.paired ? "phonelink_off" : "phonelink_setup") : "bolt"
                        iconSize: root.px(18)
                        customColor: !root.known ? Colors.outline : (root.low ? Colors.errorText : Colors.primaryText)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: root.px(2)

                    CustomText {
                        Layout.fillWidth: true
                        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
                        content: root.known ? root.battery + "%" : "—"
                        family: root.display
                        renderType: Text.QtRendering
                        size: root.px(root.battery >= 100 ? 28 : 34)
                        weight: 400
                        customColor: root.low ? Colors.error : Colors.surfaceText
                    }
                    CustomText {
                        Layout.fillWidth: true
                        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
                        content: root.name
                        size: root.px(12)
                        weight: 700
                    }
                    CustomText {
                        Layout.fillWidth: true
                        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
                        content: !root.paired ? "Pair with KDE Connect"
                               : !root.near ? "Not nearby"
                               : root.charging ? "Charging · nearby" : "Nearby"
                        size: root.px(11)
                        weight: 500
                        customColor: Colors.surfaceVariantText
                    }
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.topMargin: root.px(4)
                        Layout.alignment: root.stacked ? Qt.AlignHCenter : Qt.AlignLeft
                        visible: root.near && root.notifs > 0
                        implicitWidth: notifRow.implicitWidth + root.px(16)
                        implicitHeight: root.px(22)
                        radius: root.px(11)
                        color: Colors.tertiaryContainer
                        Row {
                            id: notifRow
                            anchors.centerIn: parent
                            spacing: root.px(4)
                            MaterialIconSymbol {
                                anchors.verticalCenter: parent.verticalCenter
                                content: "notifications"
                                iconSize: root.px(14)
                                customColor: Colors.tertiaryContainerText
                            }
                            CustomText {
                                anchors.verticalCenter: parent.verticalCenter
                                content: root.notifs.toString()
                                size: root.px(11)
                                weight: 700
                                customColor: Colors.tertiaryContainerText
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(2)
                GroupButton { icon: "ring_volume"; tip: "Ring phone"; startR: root.px(20); onActivated: ServicePhone.ring() }
                GroupButton { icon: "upload_file"; tip: "Send a file"; onActivated: GlobalStates.phoneOpen = true }
                GroupButton { icon: "content_paste_go"; tip: "Send clipboard"; endR: root.px(20); onActivated: ServicePhone.sendClipboard() }
            }
        }
    }
}
