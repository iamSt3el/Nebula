pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

ColumnLayout {
    id: root

    property var rows: []
    property bool hasDate: true
    property bool hasHours: true

    spacing: 3

    Repeater {
        model: (root.hasHours ? [{ key: "clockUse24", label: "24-hour time", def: false }] : [])
               .concat(root.hasDate ? [{ key: "clockShowDate", label: "Show date", def: true }] : [])
               .concat(root.rows)
               .concat([{ key: "clockBehind", label: "Behind the wallpaper", sub: "Trees and people stand in front of it", def: true }])

        delegate: CustomCard {
            id: row
            required property var modelData
            required property int index
            readonly property int count: 1 + (root.hasHours ? 1 : 0) + (root.hasDate ? 1 : 0) + root.rows.length

            autoRadius: false
            topRadius: row.index === 0 ? 18 : 5
            bottomRadius: row.index === row.count - 1 ? 18 : 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    CustomText { Layout.fillWidth: true; content: row.modelData.label; size: 13 }
                    CustomText {
                        visible: (row.modelData.sub ?? "") !== ""
                        Layout.fillWidth: true
                        content: row.modelData.sub ?? ""
                        size: 11
                        customColor: Colors.outline
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }

                CustomToogle {
                    isToggleOn: SettingsConfig.widgets[row.modelData.key] ?? row.modelData.def
                    onToggled: state => {
                        const o = {}
                        o[row.modelData.key] = state
                        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, o)
                    }
                }
            }
        }
    }
}
