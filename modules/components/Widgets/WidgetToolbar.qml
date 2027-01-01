import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

Item {
    id: bar

    property string shape: "circle"
    property string icon: ""
    property string value: ""
    property int valueSize: 40
    property string title: ""
    property string sub: ""
    property var facts: []
    property int factsFrom: 300
    property int titleFrom: 400

    readonly property bool portrait: bar.height > bar.width
    readonly property real along: Math.max(bar.width, bar.height)
    readonly property bool factsShown: bar.along >= bar.factsFrom
    readonly property bool titleShown: bar.along >= bar.titleFrom
    readonly property real blockHeight: value.height + (bar.titleShown ? 6 + label.height : 0)
    readonly property real roomTop: badge.y + badge.height
    readonly property real roomBottom: bar.factsShown ? pair.y : bar.height - 10
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"

    Item {
        id: badge
        x: 12
        y: 12
        width: Math.min(bar.width, bar.height) - 24
        height: width

        MaterialShapes.ShapeCanvas {
            anchors.fill: parent
            roundedPolygon: bar.shape
            color: Colors.primary
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: bar.icon
            iconSize: Math.round(badge.width * 0.46)
            fill: 1
            customColor: Colors.primaryText
        }
    }

    CustomText {
        id: value
        x: bar.portrait ? (bar.width - width) / 2 : badge.x + badge.width + 12
        y: bar.portrait ? bar.roomTop + (bar.roomBottom - bar.roomTop - bar.blockHeight) / 2 : (bar.height - height) / 2
        content: bar.value
        family: bar.display
        renderType: Text.QtRendering
        size: bar.portrait ? Math.round(bar.valueSize * 0.78) : bar.valueSize
        weight: 400
    }

    Grid {
        id: pair
        x: bar.portrait ? 16 : bar.width - width - 16
        y: bar.portrait ? bar.height - height - 16 : (bar.height - height) / 2
        columns: bar.portrait ? 1 : 2
        spacing: 2
        opacity: bar.factsShown ? 1 : 0

        Repeater {
            model: bar.facts

            Rectangle {
                id: seg
                required property var modelData
                required property int index
                readonly property real startR: seg.index === 0 ? 22 : 8
                readonly property real endR: seg.index === 1 ? 22 : 8
                width: bar.portrait ? bar.width - 32 : segRow.implicitWidth + 22
                height: bar.portrait ? 40 : 44
                color: Colors.surfaceContainerHigh
                topLeftRadius: seg.startR
                topRightRadius: bar.portrait ? seg.startR : seg.endR
                bottomLeftRadius: bar.portrait ? seg.endR : seg.startR
                bottomRightRadius: seg.endR

                Row {
                    id: segRow
                    anchors.centerIn: parent
                    spacing: 3

                    MaterialIconSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        content: seg.modelData.icon
                        iconSize: bar.portrait ? 14 : 16
                        fill: 1
                        customColor: seg.modelData.ink
                    }

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        content: seg.modelData.value
                        size: bar.portrait ? 13 : 14
                        weight: 600
                    }
                }
            }
        }
    }

    Column {
        id: label
        opacity: bar.titleShown ? 1 : 0
        x: bar.portrait ? 8 : value.x + value.width + 12
        y: bar.portrait ? value.y + value.height + 6 : (bar.height - height) / 2
        width: bar.portrait ? bar.width - 16 : (bar.factsShown ? pair.x - 8 : bar.width - 18) - x
        spacing: 2

        CustomText {
            width: parent.width
            horizontalAlignment: bar.portrait ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: bar.portrait ? Text.WordWrap : Text.NoWrap
            maximumLineCount: bar.portrait ? 2 : 1
            content: bar.title
            size: bar.portrait ? 13 : 15
            weight: 500
        }

        CustomText {
            width: parent.width
            horizontalAlignment: bar.portrait ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: bar.portrait ? Text.WordWrap : Text.NoWrap
            maximumLineCount: bar.portrait ? 2 : 1
            content: bar.sub
            size: bar.portrait ? 11 : 12
            customColor: Colors.surfaceVariantText
        }
    }
}
