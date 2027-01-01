import QtQuick
import QtQuick.Layouts
import qs.modules.customComponents

RowLayout {
    id: control

    property real level: 0
    property real peak: 0
    property bool showPeak: false
    signal moved(real value)

    spacing: 12

    M3Slider {
        wheelable: false
        Layout.preferredWidth: 200
        Layout.preferredHeight: 30
        showValueLabel: false
        peakLevel: control.peak
        showPeak: control.showPeak
        progress: control.level
        onMoved: v => control.moved(v)
    }

    CustomText {
        Layout.preferredWidth: Math.max(54, implicitWidth)
        content: Math.round(control.level * 100) + "%"
        size: 13
        weight: 600
        horizontalAlignment: Text.AlignRight
    }
}
