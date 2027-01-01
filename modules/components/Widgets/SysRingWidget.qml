import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysRing"
    sizing: "square"
    tile: WidgetSizes.small
    defaultPos: Qt.point(145, 165)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent

        WidgetWavyGauge {
            anchors.fill: parent
            anchors.margins: root.px(14)
            progress: sys.cpu / 100
        }

        Column {
            anchors.centerIn: parent
            spacing: root.px(2)

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: sys.cpu + "%"
                family: root.display
                renderType: Text.QtRendering
                size: root.px(44)
                weight: 400
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: sys.temp > 0
                content: sys.temp + "° · " + sys.tempWord
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.px(12)
            content: "CPU"
            size: root.px(11)
            weight: 600
            font.letterSpacing: 0.6
            customColor: Colors.surfaceVariantText
        }
    }
}
