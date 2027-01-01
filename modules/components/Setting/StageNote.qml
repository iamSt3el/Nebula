import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

Rectangle {
    id: note

    property bool alert: false
    property string icon: note.alert ? "warning" : "info"
    property string title: ""
    property string content: ""
    property var points: []
    property var keys: []

    readonly property bool clearInk: Math.abs(Qt.color(Colors.surfaceText).hslLightness - Qt.color(Colors.secondaryContainer).hslLightness) > 0.5
    readonly property string ink: note.alert ? Colors.errorContainerText
        : note.clearInk ? Colors.surfaceText : Colors.secondaryContainerText

    Layout.fillWidth: true
    Layout.topMargin: 11
    Layout.bottomMargin: 4
    implicitHeight: Math.max(badge.height, words.implicitHeight) + 28
    radius: 24
    color: note.alert ? Colors.errorContainer : Colors.secondaryContainer
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    Item {
        id: badge
        x: 14
        y: words.implicitHeight > 48 ? 14 : Math.round((note.height - badge.height) / 2)
        width: 44
        height: 44

        MaterialShapes.ShapeCanvas {
            anchors.fill: parent
            roundedPolygon: ShapeLibrary.get("cookie9")
            color: note.alert ? Colors.error : Colors.secondary
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: note.icon
            iconSize: 22
            fill: 1
            customColor: note.alert ? Colors.errorText : Colors.secondaryText
        }
    }

    ColumnLayout {
        id: words
        anchors.left: badge.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        CustomText {
            Layout.fillWidth: true
            visible: note.title !== ""
            content: note.title
            size: 14
            weight: 600
            wrapMode: Text.WordWrap
            customColor: note.ink
        }

        CustomText {
            Layout.fillWidth: true
            visible: note.content !== ""
            content: note.content
            textFormat: Text.PlainText
            size: 13
            lineHeight: 1.1
            wrapMode: Text.Wrap
            customColor: note.ink
        }

        Repeater {
            model: note.points

            CustomText {
                required property var modelData
                Layout.fillWidth: true
                content: "<b>" + modelData.lead + ".</b> " + modelData.text
                textFormat: Text.StyledText
                size: 13
                lineHeight: 1.1
                wrapMode: Text.Wrap
                customColor: note.ink
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: note.keys.length > 0
            spacing: 8

            Repeater {
                model: note.keys

                Row {
                    id: combo
                    required property var modelData
                    spacing: 8

                    HyprKeyCaps {
                        anchors.verticalCenter: parent.verticalCenter
                        keyString: combo.modelData.keys
                        capSize: 24
                        capColor: Colors.secondaryText
                        textColor: note.ink
                        joinColor: note.ink
                    }

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        rightPadding: 8
                        content: combo.modelData.text
                        size: 13
                        customColor: note.ink
                    }
                }
            }
        }
    }
}
