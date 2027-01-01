import QtQuick
import qs.modules.customComponents

StageLevelRow {
    id: stepRow

    property var stage: ({})
    property bool on: false
    property real minutes: 1
    readonly property string key: stepRow.stage.key ?? ""

    signal changed(string field, var v)

    icon: stepRow.stage.icon ?? ""
    title: stepRow.stage.title ?? ""
    dimmed: !stepRow.on
    from: 1
    to: 120
    current: stepRow.minutes
    format: v => Math.round(v) + " min"
    onCommitted: v => stepRow.changed("Minutes", Math.round(v))

    CustomToogle {
        isToggleOn: stepRow.on
        onToggled: state => stepRow.changed("Enabled", state)
    }
}
