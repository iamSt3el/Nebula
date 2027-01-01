import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysTopApps"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(3))
    defaultPos: Qt.point(1465, 605)
    readonly property var apps: sys.processes
    readonly property real peak: Math.max(1, ...root.apps.map(a => a.cpu))

    SysNowData {
        id: sys
        preview: root.preview
        wantProcesses: true
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        CustomText {
            x: root.px(18)
            y: root.px(14)
            content: "Top apps"
            size: root.px(13)
            weight: 500
        }
        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: root.px(18)
            y: root.px(14)
            content: "CPU"
            size: root.px(12)
            customColor: Colors.surfaceVariantText
        }

        Column {
            id: list
            x: root.px(12)
            y: root.px(40)
            width: parent.width - root.px(24)
            height: parent.height - root.px(40) - root.px(12)
            spacing: root.px(4)

            readonly property int count: Math.max(1, root.apps.length)
            readonly property real rowH: Math.min(root.px(84), (height - spacing * (count - 1)) / count)

            Repeater {
                model: root.apps

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: app
                    required property var modelData
                    required property int index

                    readonly property bool lead: app.index === 0
                    readonly property real topR: root.px(app.lead ? 18 : 8)
                    readonly property real bottomR: root.px(app.index === root.apps.length - 1 ? 18 : 8)

                    width: list.width
                    height: list.rowH
                    color: app.lead ? Colors.primary : Colors.surfaceContainerHigh
                    topLeftRadius: app.topR
                    topRightRadius: app.topR
                    bottomLeftRadius: app.bottomR
                    bottomRightRadius: app.bottomR

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        visible: !app.lead
                        width: Math.max(28, Math.round(parent.width * Math.min(1, app.modelData.cpu / root.peak)))
                        height: parent.height
                        color: Colors.primaryContainer
                        topLeftRadius: app.topR
                        bottomLeftRadius: app.bottomR
                        topRightRadius: root.px(8)
                        bottomRightRadius: root.px(8)

                        Behavior on width { SpatialAnim {} }
                    }

                    CustomText {
                        x: root.px(14)
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - root.px(14) - root.px(56)
                        content: app.modelData.name
                        size: root.px(14)
                        weight: app.lead ? 600 : 400
                        customColor: app.lead ? Colors.primaryText : Colors.surfaceText
                    }
                    CustomText {
                        anchors.right: parent.right
                        anchors.rightMargin: root.px(14)
                        anchors.verticalCenter: parent.verticalCenter
                        content: Math.round(app.modelData.cpu) + "%"
                        size: root.px(14)
                        weight: app.lead ? 700 : 600
                        customColor: app.lead ? Colors.primaryText : Colors.surfaceText
                    }
                }
            }
        }

        CustomText {
            anchors.centerIn: parent
            visible: root.apps.length === 0
            content: "Measuring…"
            size: root.px(13)
            weight: 600
            customColor: Colors.outline
        }
    }
}
