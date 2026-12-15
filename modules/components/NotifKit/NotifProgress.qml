import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

ColumnLayout {
    id: prog

    property var notif: null
    property color subInk: Colors.surfaceVariantText
    readonly property int value: prog.notif?.progressValue ?? -1
    readonly property string detail: prog.notif?.progressDetail ?? ""

    visible: prog.value >= 0
    spacing: 6

    M3WavyProgressBar {
        Layout.fillWidth: true
        Layout.preferredHeight: 10
        waveAmplitude: 0
        activeColor: Colors.primary
        trackColor: Colors.secondaryContainer
        progress: Math.max(0, prog.value) / 100
        Behavior on progress { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
    }

    CustomText {
        Layout.fillWidth: true
        content: prog.value + "%" + (prog.detail !== "" ? " · " + prog.detail : "")
        size: 12
        weight: 500
        customColor: prog.subInk
        elide: Text.ElideRight
        maximumLineCount: 1
    }
}
