pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.settings
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    id: root

    property var issue: ({})
    property bool selected: false
    property bool fixed: false

    signal picked
    signal fixToggled

    readonly property bool canFix: root.issue.replacement !== null && root.issue.replacement !== undefined
    readonly property color dot: root.issue.kind === "error" ? Colors.error
                               : root.issue.kind === "style" ? Colors.tertiary : Colors.outline

    function esc(s) {
        return String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    implicitHeight: col.implicitHeight + 20
    height: implicitHeight
    radius: 16
    color: root.selected ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    border.width: root.selected ? 1.5 : 0
    border.color: Qt.alpha(root.dot, 0.7)
    opacity: root.fixed ? 0.72 : 1

    Behavior on color { ColorAnimation { duration: M3Motion.effects.fastDuration } }

    RippleEffect {
        anchors.fill: parent
        radius: root.radius
        onClicked: root.picked()
    }

    Column {
        id: col
        x: 12
        y: 10
        width: parent.width - 24
        spacing: 6

        Row {
            width: parent.width
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: root.dot
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 16 - (fixMark.visible ? fixMark.width + 8 : 0)
                content: root.issue.title ?? ""
                size: 13
                weight: 600
            }
            MaterialIconSymbol {
                id: fixMark
                visible: root.fixed
                anchors.verticalCenter: parent.verticalCenter
                content: "check_circle"
                fill: 1
                iconSize: 16
                customColor: Colors.tertiary
            }
        }

        Text {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.canFix && (root.issue.text ?? "") !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.StyledText
            font.family: Appearance.fontFamily
            font.pixelSize: 13
            color: Colors.surfaceVariantText
            text: "<s><font color='" + Colors.outline + "'>" + root.esc(root.issue.text) + "</font></s>  →  <b><font color='" + Colors.primary + "'>"
                  + (root.issue.replacement === "" ? "(remove)" : root.esc(root.issue.replacement)) + "</font></b>"
        }

        CustomText {
            visible: !root.canFix && (root.issue.text ?? "") !== "" && root.issue.kind !== "error"
            width: parent.width
            content: "“" + (root.issue.text ?? "") + "”"
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.italic: true
            size: 12
            customColor: Colors.surfaceVariantText
        }

        CustomText {
            visible: root.selected || !root.canFix
            width: parent.width
            content: root.issue.message ?? ""
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            size: 12
            customColor: Colors.surfaceVariantText
        }

        CustomText {
            visible: root.selected && (root.issue.why ?? "") !== ""
            width: parent.width
            content: "Why: " + (root.issue.why ?? "")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            size: 12
            customColor: Colors.tertiary
        }

        Row {
            visible: root.selected && root.canFix
            spacing: 6
            M3Button {
                size: "xsmall"
                variant: root.fixed ? "tonal" : "filled"
                icon: root.fixed ? "undo" : "check"
                label: root.fixed ? "Undo" : "Fix"
                onClicked: root.fixToggled()
            }
        }
    }
}
