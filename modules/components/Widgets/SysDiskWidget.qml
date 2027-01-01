import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "sysDisk"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1355, 55)
    backdropRadius: Math.min(width, height) / 2
    readonly property bool narrow: root.portrait || root.width < 300

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        WidgetTrack {
            anchors.fill: parent
            anchors.margins: 16
            portrait: root.portrait
            progress: sys.disk / 100
            title: Math.round(sys.diskFree) + (root.narrow ? " GB" : " GB free")
            sub: root.portrait ? "free of " + Math.round(sys.diskTotal) + " GB"
                               : Math.round(sys.diskUsed) + " of " + Math.round(sys.diskTotal) + " GB used"
            thumbIcon: "hard_drive"
            endText: sys.disk + "%"
        }
    }
}
