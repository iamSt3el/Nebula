pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 4

    readonly property var theme: SettingsConfig.theme ?? ({})
    readonly property bool active: root.theme.colorSource === "preset"
    readonly property bool dark: (root.theme.matugenTheme ?? "dark") !== "light"
    property var themes: []
    property bool details: false
    readonly property var names: ["From wallpaper"].concat(root.themes.map(t => t.name))
    readonly property string currentName: root.active && root.family ? root.family.name : "From wallpaper"

    function pickName(name) {
        const fam = root.themes.find(t => t.name === name)
        if (fam)
            root.pickFamily(fam)
        else
            root.useWallpaper()
    }

    readonly property var family: root.themes.find(t => t.id === root.theme.preset) ?? root.themes[0] ?? null
    readonly property var flavour: root.family ? root.flavourFor(root.family, root.dark) : null
    readonly property string accentName: {
        if (!root.family || !root.flavour)
            return ""
        const chosen = (root.theme.presetAccents ?? {})[root.family.id] ?? ""
        if (chosen !== "" && root.flavour.accents[chosen])
            return chosen
        return root.aliasOf(root.family, root.flavour, root.family.primary)
    }

    function aliasOf(fam, fl, name) {
        const a = (fam.alias ?? {})[fl.id] ?? {}
        const n = a[name] ?? name
        return fl.accents[n] ? n : Object.keys(fl.accents)[0]
    }

    function flavourFor(fam, isDark) {
        const want = isDark ? root.theme.presetDark : root.theme.presetLight
        const fl = fam.flavours
        return fl.find(f => f.id === want && f.dark === isDark) ?? fl.find(f => f.dark === isDark) ?? fl[0]
    }

    function patch(p) {
        SettingsConfig.theme = Object.assign({}, SettingsConfig.theme, p)
        applyTimer.restart()
    }

    function useWallpaper() {
        if (!root.active)
            return
        root.patch({ colorSource: "wallpaper" })
    }

    function pickFamily(fam) {
        root.patch({ colorSource: "preset", preset: fam.id })
    }

    function pickFlavour(fl) {
        const p = { colorSource: "preset", preset: root.family.id }
        p[fl.dark ? "presetDark" : "presetLight"] = fl.id
        if (fl.dark !== root.dark)
            p.matugenTheme = fl.dark ? "dark" : "light"
        root.patch(p)
    }

    function pickAccent(name) {
        const map = Object.assign({}, root.theme.presetAccents ?? {})
        map[root.family.id] = name
        root.patch({ colorSource: "preset", presetAccents: map })
    }

    Timer {
        id: applyTimer
        interval: 350
        onTriggered: ServiceWallpaper.applyTheme()
    }

    FileView {
        path: Quickshell.shellDir + "/cli/nebula/presets.json"
        onLoaded: {
            try {
                root.themes = JSON.parse(text())
            } catch (e) {
                console.warn("[ThemePresets] cannot parse presets.json:", e)
            }
        }
    }

    CustomCard {
        autoRadius: false
        topRadius: 20
        bottomRadius: 5
        visible: root.details && root.active && !!root.family

        CustomText { content: "Flavour"; size: 14 }
        CustomText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            content: !root.family ? ""
                : root.family.flavours.some(f => f.dark) && root.family.flavours.some(f => !f.dark)
                    ? "Follows light and dark mode. Picking a flavour switches the mode to match."
                    : "Only has a " + (root.family.flavours[0].dark ? "dark" : "light") + " flavour, so it stays that way in both modes"
            size: 12
            customColor: Colors.outline
        }

        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6

            Repeater {
                model: root.family ? root.family.flavours : []

                delegate: Rectangle {
                    id: chip

                    required property var modelData
                    readonly property bool selected: root.flavour && root.flavour.id === chip.modelData.id

                    width: chipRow.implicitWidth + 26
                    height: 36
                    radius: 12
                    color: chip.selected ? Colors.secondaryContainer : chipArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainer

                    RowLayout {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 8

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            color: chip.modelData.surfaces[2]
                            border.width: 1
                            border.color: Colors.outline
                        }
                        CustomText {
                            content: chip.modelData.name
                            size: 13
                            weight: chip.selected ? 600 : 500
                            customColor: chip.selected ? Colors.secondaryContainerText : Colors.surfaceText
                        }
                        MaterialIconSymbol {
                            content: chip.modelData.dark ? "dark_mode" : "light_mode"
                            iconSize: 14
                            customColor: chip.selected ? Colors.secondaryContainerText : Colors.surfaceVariantText
                        }
                    }

                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pickFlavour(chip.modelData)
                    }
                }
            }
        }
    }

    CustomCard {
        autoRadius: false
        topRadius: 5
        bottomRadius: 20
        visible: root.details && root.active && !!root.flavour

        CustomText { content: "Accent · " + root.accentName; size: 14 }
        CustomText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            content: "Leads buttons, sliders and highlights. Remembered for each theme."
            size: 12
            customColor: Colors.outline
        }

        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 8

            Repeater {
                model: root.flavour ? Object.keys(root.flavour.accents) : []

                delegate: Rectangle {
                    id: dot

                    required property string modelData
                    readonly property bool selected: root.accentName === dot.modelData

                    width: 30
                    height: 30
                    radius: 15
                    color: root.flavour.accents[dot.modelData]
                    border.width: dot.selected ? 3 : 1
                    border.color: dot.selected ? Colors.surfaceText : Qt.alpha(Colors.outline, 0.4)

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: dot.selected
                        content: "check"
                        iconSize: 16
                        customColor: root.flavour.surfaces[2]
                    }

                    CustomToolTip {
                        content: dot.modelData
                        visible: dotArea.containsMouse
                    }

                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pickAccent(dot.modelData)
                    }
                }
            }
        }
    }
}
