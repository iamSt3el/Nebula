import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

StageRow {
    id: row

    property real from: 0
    property real to: 1
    property real current: 0
    property real step: 0
    property var format: v => String(Math.round(v))
    property real peak: 0
    property bool showPeak: false
    property bool dimmed: false
    property real valueWidth: 54
    signal moved(real value)
    signal committed(real value)

    property real shown: row.current
    onCurrentChanged: row.shown = row.current

    function snap(v) {
        const s = row.step > 0 ? Math.round((v - row.from) / row.step) * row.step + row.from : v
        return Math.max(row.from, Math.min(row.to, s))
    }

    M3Slider {
        enabled: !row.dimmed
        opacity: row.dimmed ? 0.38 : 1
        wheelable: false
        Layout.preferredWidth: 200
        Layout.preferredHeight: 30
        from: row.from
        to: row.to
        showValueLabel: false
        peakLevel: row.peak
        showPeak: row.showPeak
        progress: (row.current - row.from) / Math.max(1e-6, row.to - row.from)
        onMoved: v => {
            row.shown = row.snap(v)
            row.moved(row.shown)
        }
        onCommitted: v => row.committed(row.snap(v))
    }

    CustomText {
        Layout.preferredWidth: Math.max(row.valueWidth, implicitWidth)
        Layout.leftMargin: 4
        opacity: row.dimmed ? 0.38 : 1
        content: row.format(row.shown)
        size: 13
        weight: 600
        horizontalAlignment: Text.AlignRight
    }
}
