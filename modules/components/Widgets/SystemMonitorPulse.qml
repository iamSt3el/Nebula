import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

// CPU history as the hero, with the other metrics demoted to a footer strip.
// The existing default/compact styles are both gauge grids — this one is about
// the trend over time rather than the instant reading.
WidgetHost {
    id: root
    configKey: "sysMonitor"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(120, 120)

    // Previews read canned values and never start the pollers
    readonly property var si: root.preview ? PreviewData : ServiceSystemInfo

    Component.onCompleted: {
        root.si.retain()   // no-op on PreviewData
        if (root.preview) {
            // Canned curve so the gallery card reads as a chart rather than a flat line
            const seed = [22, 28, 25, 34, 44, 39, 48, 61, 55, 42, 38, 46, 52, 49,
                          41, 35, 30, 27, 33, 45, 58, 66, 59, 47, 40, 36, 31, 42]
            for (let i = 0; i < seed.length; i++) cpuSpark.addValue(seed[i])
        }
    }
    Component.onDestruction: root.si.release()

    readonly property string loadColor: {
        const c = root.si.cpuUsage
        if (c > 0.85) return Colors.error
        if (c > 0.60) return Colors.tertiary
        return Colors.primary
    }

    Connections {
        target: ServiceSystemInfo
        enabled: !root.preview
        function onCpuUsageChanged() {
            cpuSpark.addValue(root.si.cpuUsage * 100)
        }
    }

    WidgetCard {
        anchors.fill: parent

        // ── Header ────────────────────────────────────────────────────
        RowLayout {
            id: header
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.px(16)
            spacing: root.px(8)

            MaterialIconSymbol { content: "monitoring"; iconSize: root.px(16); customColor: Colors.primary }
            CustomText { content: "Load"; size: root.px(13); customColor: Colors.primary }

            Item { Layout.fillWidth: true }

            MaterialIconSymbol {
                visible: !root.compact && (root.si.fanRpms ?? []).length > 0
                content: "mode_fan"
                iconSize: root.px(14)
                customColor: Colors.outline
            }
            CustomText {
                visible: !root.compact && (root.si.fanRpms ?? []).length > 0
                Layout.rightMargin: root.px(6)
                content: (root.si.fanRpms ?? []).join(" · ") + " rpm"
                size: root.px(12)
                customColor: Colors.outline
            }

            MaterialIconSymbol { content: "thermostat"; iconSize: root.px(14); customColor: Colors.outline }
            CustomText {
                content: Math.round(root.si.cpuTemp) + "°C"
                size: root.px(12)
                customColor: Colors.outline
            }
        }

        // ── Hero reading ──────────────────────────────────────────────
        RowLayout {
            id: hero
            anchors.left: parent.left
            anchors.leftMargin: root.px(18)
            anchors.top: header.bottom
            anchors.topMargin: root.px(6)
            spacing: root.px(8)

            CustomText {
                content: Math.round(root.si.cpuUsage * 100) + "%"
                size: root.px(34)
                weight: 400
                customColor: root.loadColor
                font.family: SettingsConfig.general.displayFont ?? "Titan One"
            }

            CustomText {
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: root.px(7)
                content: "CPU"
                size: root.px(12)
                customColor: Colors.outline
            }
        }

        // ── History ───────────────────────────────────────────────────
        CustomSparkline {
            id: cpuSpark
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.px(16)
            anchors.rightMargin: root.px(16)
            anchors.top: hero.bottom
            anchors.topMargin: root.px(4)
            anchors.bottom: footer.top
            anchors.bottomMargin: root.px(12)
            maxPoints: 60
            lineColor: root.loadColor
            lineWidth: root.px(1.5)
            filled: true
        }

        // ── Footer metrics ────────────────────────────────────────────
        RowLayout {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.px(18)
            anchors.rightMargin: root.px(18)
            anchors.bottomMargin: root.px(14)
            spacing: 0

            Repeater {
                model: [
                    { icon: "memory_alt", label: "RAM",  value: Math.round(root.si.memUsage  * 100) + "%" },
                    { icon: "auto_awesome_mosaic", label: "GPU", value: Math.round(root.si.gpuUsage * 100) + "%" },
                    { icon: "hard_drive", label: "DISK", value: Math.round(root.si.diskUsage * 100) + "%" }
                ]

                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: root.px(root.compact ? 3 : 6)

                    MaterialIconSymbol {
                        visible: !root.compact
                        content: modelData.icon
                        iconSize: root.px(13)
                        customColor: Colors.outline
                    }
                    CustomText { content: modelData.label; size: root.px(root.compact ? 10 : 11); customColor: Colors.outline }
                    CustomText { content: modelData.value; size: root.px(root.compact ? 11 : 12) }
                }
            }
        }
    }
}
