import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string detail: ""
    property color detailColor: Colors.surfaceVariantText
    property color iconColor: Colors.surfaceVariantText
    property real iconFill: 0
    property string kind: "plain"
    property bool checked: false

    readonly property bool interactive: root.kind !== "plain" && root.enabled

    signal toggled(bool on)

    Layout.fillWidth: true
    implicitHeight: 36
    opacity: root.enabled ? 1 : 0.55

    RippleEffect {
        anchors.fill: parent
        radius: 12
        enabled: root.interactive
        hoverEnabled: root.interactive
        onClicked: root.toggled(!root.checked)
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 4
            rightMargin: 4
        }
        spacing: 12

        MaterialIconSymbol {
            content: root.kind === "check" ? (root.checked ? "check_box" : "check_box_outline_blank") : root.icon
            iconSize: root.kind === "check" ? 22 : 20
            fill: root.kind === "check" ? (root.checked ? 1 : 0) : root.iconFill
            customColor: root.kind === "check" ? (root.checked ? Colors.primary : Colors.outline) : root.iconColor
        }

        CustomText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            content: root.label
            size: 14
            weight: 400
        }

        CustomText {
            visible: root.detail !== ""
            Layout.maximumWidth: 200
            content: root.detail
            size: 12
            weight: 400
            customColor: root.detailColor
            horizontalAlignment: Text.AlignRight
        }

        CustomToogle {
            visible: root.kind === "switch"
            enabled: root.interactive
            Layout.preferredHeight: 26
            Layout.preferredWidth: 42
            isToggleOn: root.checked
            showIcons: false
            onToggled: on => root.toggled(on)
        }
    }
}
