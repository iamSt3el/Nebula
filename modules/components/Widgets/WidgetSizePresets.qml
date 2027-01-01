import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: sizeGroup

    property var target: null
    signal picked(int cols, int rows)

    readonly property var t: sizeGroup.target
    readonly property var rule: sizeGroup.t !== null ? WidgetSizes.rules[sizeGroup.t.sizing] ?? null : null
    readonly property bool sizable: sizeGroup.rule !== null
    readonly property var presets: {
        if (!sizeGroup.sizable)
            return []
        const names = sizeGroup.rule.steps.length > 3 ? ["S", "M", "L", "XL"] : ["S", "M", "L"]
        const flip = sizeGroup.t.upright
        return sizeGroup.rule.steps.map((s, i) => ({ label: names[i], c: s[flip ? 1 : 0], r: s[flip ? 0 : 1] }))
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
                    content: ({ S: "Small", M: "Medium", L: "Large", XL: "Extra large" })[preset.modelData.label] + " · " + preset.modelData.c + "×" + preset.modelData.r + " cells"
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
