import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: sizeGroup

    property var target: null
    signal picked(int cols, int rows)

    readonly property var t: sizeGroup.target
    readonly property bool sizable: t !== null && t.resizable
        && (t.spanMin.width !== t.spanMax.width || t.spanMin.height !== t.spanMax.height)
    readonly property var presets: {
        if (!sizable)
            return []
        const home = Qt.size(Math.max(t.spanMin.width, Math.min(t.spanMax.width, t.homeSpan.width)),
                             Math.max(t.spanMin.height, Math.min(t.spanMax.height, t.homeSpan.height)))
        const m = { label: "M", c: home.width, r: home.height }
        const sm = { label: "S", c: t.spanMin.width, r: t.spanMin.height }
        const lg = { label: "L", c: Math.min(t.spanMax.width, home.width + 1),
                     r: Math.min(t.spanMax.height, home.height + 1) }
        const out = []
        if (sm.c !== m.c || sm.r !== m.r) out.push(sm)
        out.push(m)
        if (lg.c !== m.c || lg.r !== m.r) out.push(lg)
        return out
    }

    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    visible: sizable
    implicitHeight: 40
    implicitWidth: sizeRow.implicitWidth + 6
    radius: 20
    color: Colors.surfaceContainerHigh

    RowLayout {
        id: sizeRow
        anchors.centerIn: parent
        spacing: 2

        Repeater {
            model: sizeGroup.presets

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                id: preset
                required property var modelData
                readonly property bool on: sizeGroup.t !== null
                    && sizeGroup.t.cols === preset.modelData.c && sizeGroup.t.rows === preset.modelData.r
                implicitWidth: 36
                implicitHeight: 34
                radius: 17
                color: preset.on ? Colors.secondaryContainer
                    : presetArea.containsMouse ? Qt.alpha(Colors.surfaceText, 0.08) : "transparent"

                CustomText {
                    anchors.centerIn: parent
                    content: preset.modelData.label
                    size: 12
                    weight: preset.on ? 700 : 500
                    customColor: preset.on ? Colors.secondaryContainerText : Colors.surfaceVariantText
                }

                MouseArea {
                    id: presetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sizeGroup.picked(preset.modelData.c, preset.modelData.r)
                }

                CustomToolTip {
                    content: ({ S: "Small", M: "Medium", L: "Large" })[preset.modelData.label] + " · " + preset.modelData.c + "×" + preset.modelData.r + " cells"
                    visible: presetArea.containsMouse
                }
            }
        }

        CustomText {
            Layout.leftMargin: 4
            Layout.rightMargin: 8
            content: sizeGroup.t ? sizeGroup.t.cols + "×" + sizeGroup.t.rows : ""
            size: 11
            weight: 600
            customColor: Colors.outline
        }
    }
}
