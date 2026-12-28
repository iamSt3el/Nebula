import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property real maxHeight: 600
    property var picked: null

    readonly property var monitors: ServiceBrightness.monitors
    readonly property var current: root.picked && root.monitors.indexOf(root.picked) >= 0 ? root.picked : (root.monitors[0] ?? null)
    readonly property string displayFamily: SettingsConfig.general.displayFont ?? "Titan One"

    implicitWidth: 360
    implicitHeight: Math.min(root.maxHeight, headerRow.implicitHeight + frame.spacing + column.implicitHeight + 24)

    function pct(v) {
        return Math.round(Math.max(0, v ?? 0) * 100)
    }

    function nameOf(m) {
        const model = m?.screen?.model ?? ""
        if (model !== "" && model !== "Unknown")
            return model
        return root.isInternal(m) ? "Built-in display" : "External display"
    }

    function isInternal(m) {
        return /^(eDP|LVDS|DSI)/i.test(m?.screen?.name ?? "")
    }

    function matchAll() {
        if (!root.current)
            return
        for (const m of root.monitors)
            if (m !== root.current && m.ready)
                m.setBrightness(root.current.brightness)
    }

    component SectionLabel: CustomText {
        Layout.topMargin: 6
        Layout.leftMargin: 4
        Layout.bottomMargin: 2
        size: 12
        weight: 500
        customColor: Colors.surfaceVariantText
    }

    ColumnLayout {
        id: frame
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            Layout.leftMargin: 4
            spacing: 10

            HeroTag { key: "heading"; item: brightHeading; target: true }
            CustomText {
                id: brightHeading
                Layout.fillWidth: true
                content: "Brightness"
                family: root.displayFamily
                size: 22
                renderType: Text.QtRendering
            }

            M3IconButton {
                visible: root.monitors.length > 1
                icon: "link"
                iconSize: 20
                iconColor: Colors.surfaceVariantText
                tip: "Set every display to " + root.pct(root.current?.brightness) + "%"
                onClicked: root.matchAll()
            }

            M3IconButton {
                id: displayGear
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                icon: "settings"
                iconSize: 20
                tip: "Display settings"
                onClicked: GlobalStates.openQuickSettings(15, displayGear)
            }
        }

        SmoothFlickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: column.implicitHeight
            interactive: contentHeight > height
            ScrollBar.vertical: CustomScrollBar {}

            ColumnLayout {
                id: column
                width: parent.width
                spacing: 6

                SectionLabel { content: root.monitors.length > 1 ? "Displays" : "Display" }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        id: monRep
                        model: root.monitors

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index
                            readonly property bool sel: card.modelData === root.current
                            readonly property bool live: card.modelData.ready
                            readonly property real topR: card.index === 0 ? 24 : 6
                            readonly property real botR: card.index === monRep.count - 1 ? 24 : 6
                            readonly property color ink: card.sel ? Colors.primaryContainerText : Colors.surfaceText
                            readonly property color soft: card.sel ? Qt.alpha(Colors.primaryContainerText, 0.8) : Colors.surfaceVariantText
                            readonly property string port: (card.modelData.screen?.name ?? "")
                                + (card.modelData.screen ? ", " + card.modelData.screen.width + "×" + card.modelData.screen.height : "")
                            readonly property string presetName: card.modelData.colorPreset > 0 ? ServiceBrightness.presetLabel(card.modelData.colorPreset) : ""

                            Layout.fillWidth: true
                            implicitHeight: body.implicitHeight + 24
                            clip: true
                            HeroTag { key: card.sel ? "pour" : "-"; item: card; target: true }
                            property bool poured: false
                            color: card.poured ? Qt.alpha(Colors.primaryContainer, 0) : card.sel ? Colors.primaryContainer
                                 : cardArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                            topLeftRadius: card.topR
                            topRightRadius: card.topR
                            bottomLeftRadius: card.botR
                            bottomRightRadius: card.botR
                            Behavior on color { enabled: !card.poured; EffectsColorAnim {} }

                            CustomMouseArea {
                                id: cardArea
                                enabled: !card.sel
                                hoverEnabled: true
                                topLeftRadius: card.topR
                                topRightRadius: card.topR
                                bottomLeftRadius: card.botR
                                bottomRightRadius: card.botR
                                onClicked: root.picked = card.modelData
                            }

                            ColumnLayout {
                                id: body
                                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 14; topMargin: 12 }
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        radius: 20
                                        color: card.sel ? Colors.primaryContainerText : Colors.surfaceContainerHighest
                                        Behavior on color { EffectsColorAnim {} }

                                        MaterialIconSymbol {
                                            anchors.centerIn: parent
                                            content: root.isInternal(card.modelData) ? "laptop" : "desktop_windows"
                                            iconSize: 22
                                            fill: 1
                                            customColor: card.sel ? Colors.primaryContainer : Colors.surfaceVariantText
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 2

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: root.nameOf(card.modelData)
                                            size: 14
                                            weight: card.sel ? 600 : 500
                                            customColor: card.ink
                                            elide: Text.ElideRight
                                        }

                                        CustomText {
                                            Layout.fillWidth: true
                                            content: !card.live ? card.port + ", reading…"
                                                   : !card.sel && card.presetName !== "" ? card.port + ", " + card.presetName : card.port
                                            size: 12
                                            customColor: card.soft
                                            elide: Text.ElideRight
                                        }
                                    }

                                    HeroTag { key: card.sel ? "percent" : "-"; item: cardPct; target: true; textMorph: true }
                                    CustomText {
                                        id: cardPct
                                        content: root.pct(card.modelData.brightness) + (card.sel ? "" : "%")
                                        family: card.sel ? root.displayFamily : Appearance.fontFamily
                                        size: card.sel ? 26 : 14
                                        weight: 600
                                        renderType: Text.QtRendering
                                        customColor: card.sel ? Colors.primaryContainerText : Colors.surfaceVariantText
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: card.sel ? selOnly.implicitHeight : smallSlider.height
                                    Behavior on Layout.preferredHeight { SpatialAnim {} }

                                    ExpressiveSlider {
                                        id: smallSlider
                                        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 52 }
                                        height: 24
                                        interactive: card.live && !card.sel
                                        opacity: card.sel ? 0 : (card.live ? 1 : 0.5)
                                        Behavior on opacity { EffectsAnim {} }
                                        value: card.modelData.brightness ?? 0
                                        onMoved: v => card.modelData.setBrightness(Math.max(0.01, v))
                                    }

                                ColumnLayout {
                                    id: selOnly
                                    anchors { left: parent.left; right: parent.right; top: parent.top }
                                    enabled: card.sel
                                    spacing: 10
                                    opacity: card.sel ? 1 : 0
                                    Behavior on opacity { EffectsAnim {} }

                                    ExpressiveSlider {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        interactive: card.live
                                        opacity: card.live ? 1 : 0.5
                                        value: card.modelData.brightness ?? 0
                                        glyph: card.modelData.brightness > 0.66 ? "brightness_7"
                                             : card.modelData.brightness > 0.33 ? "brightness_6" : "brightness_5"
                                        accent: Colors.primaryContainerText
                                        onAccent: Colors.primaryContainer
                                        track: Qt.alpha(Colors.primaryContainerText, 0.22)
                                        onTrack: Colors.primaryContainerText
                                        onMoved: v => card.modelData.setBrightness(Math.max(0.01, v))
                                    }

                                    RowLayout {
                                        visible: card.modelData.hasContrast
                                        Layout.fillWidth: true
                                        spacing: 10

                                        CustomText {
                                            Layout.preferredWidth: 62
                                            content: "Contrast"
                                            size: 12
                                            weight: 600
                                            customColor: Colors.primaryContainerText
                                        }

                                        ExpressiveSlider {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            interactive: card.live
                                            value: card.modelData.contrast ?? 0
                                            glyph: "contrast"
                                            accent: Colors.primaryContainerText
                                            onAccent: Colors.primaryContainer
                                            track: Qt.alpha(Colors.primaryContainerText, 0.22)
                                            onTrack: Colors.primaryContainerText
                                            onMoved: v => card.modelData.setContrast(v)
                                        }

                                        CustomText {
                                            Layout.preferredWidth: 28
                                            horizontalAlignment: Text.AlignRight
                                            content: root.pct(card.modelData.contrast)
                                            size: 12
                                            weight: 600
                                            customColor: Colors.primaryContainerText
                                        }
                                    }

                                    M3ButtonGroup {
                                        visible: card.modelData.colorPresets.length > 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        fillWidth: true
                                        enabled: card.live
                                        model: card.modelData.colorPresets.map(v => ({ value: v, label: ServiceBrightness.presetLabel(v) }))
                                        activeCheck: v => v === card.modelData.colorPreset
                                        activeColor: Colors.primaryContainerText
                                        activeTextColor: Colors.primaryContainer
                                        inactiveColor: Qt.alpha(Colors.primaryContainerText, 0.16)
                                        inactiveTextColor: Colors.primaryContainerText
                                        onSegmentClicked: v => card.modelData.setColorPreset(v)
                                    }
                                }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
