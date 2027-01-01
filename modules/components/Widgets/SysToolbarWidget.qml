import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root

    configKey: "sysToolbar"
    sizing: "bar"
    tile: Qt.size(WidgetSizes.span(4), WidgetSizes.span(1))
    defaultPos: Qt.point(145, 55)
    backdropRadius: Math.min(width, height) / 2

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: Math.min(width, height) / 2

        WidgetToolbar {
            anchors.fill: parent
            shape: "cookie4"
            icon: "memory"
            value: sys.cpu + "%"
            valueSize: 38
            title: "CPU"
            sub: sys.temp > 0 ? sys.temp + "° · " + sys.tempWord : sys.cpuName
            titleFrom: 300
            factsFrom: root.portrait ? 300 : 400
            facts: [{ icon: "memory_alt", value: sys.mem + "%", ink: Colors.primary },
                    { icon: "hard_drive", value: sys.disk + "%", ink: Colors.surfaceVariantText }]
        }
    }
}
