import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysTopApps"
    tile: Qt.size(WidgetSizes.span(2), WidgetSizes.span(2.5))
    defaultPos: Qt.point(1465, 605)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)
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
            x: 18
            y: 14
            content: "Top apps"
            size: 13
            weight: 500
        }
        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: 14
            content: "CPU"
            size: 12
            customColor: Colors.surfaceVariantText
        }

        Column {
            id: list
            x: 12
            y: 40
            width: parent.width - 24
            height: parent.height - 40 - 12
            spacing: 4

            readonly property int count: Math.max(1, root.apps.length)
            readonly property real rowH: Math.min(52, (height - spacing * (count - 1)) / count)

            Repeater {
                model: root.apps

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: app
                    required property var modelData
                    required property int index

                    readonly property bool lead: app.index === 0
                    readonly property real topR: app.lead ? 18 : 8
                    readonly property real bottomR: app.index === root.apps.length - 1 ? 18 : 8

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
                        topRightRadius: 8
                        bottomRightRadius: 8

                        Behavior on width { SpatialAnim {} }
                    }

                    CustomText {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 14 - 56
                        content: app.modelData.name
                        size: 14
                        weight: app.lead ? 600 : 400
                        customColor: app.lead ? Colors.primaryText : Colors.surfaceText
                    }
                    CustomText {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        content: Math.round(app.modelData.cpu) + "%"
                        size: 14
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
            size: 13
            weight: 600
            customColor: Colors.outline
        }
    }
}
