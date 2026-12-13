import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysRing"
    tile: WidgetSizes.small
    defaultPos: Qt.point(145, 165)
    resizable: true
    minSpan: Qt.size(2, 2)
    maxSpan: Qt.size(4, 4)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent

        WidgetWavyGauge {
            anchors.fill: parent
            anchors.margins: 14
            progress: sys.cpu / 100
        }

        Column {
            anchors.centerIn: parent
            spacing: 2

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.cpu + "%"
                family: root.display
                renderType: Text.QtRendering
                size: 44
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: sys.temp > 0
                content: sys.temp + "° · " + sys.tempWord
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            content: "CPU"
            size: 11
            weight: 600
            font.letterSpacing: 0.6
            customColor: Colors.surfaceVariantText
        }
    }
}
