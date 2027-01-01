import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property var starters
    property string chosen: ""
    property string own: ""
    property int hovered: -1

    signal picked(string path)
    signal browse()

    readonly property int pickedAt: root.starters.findIndex(s => s.path === root.chosen)
    readonly property int grown: root.hovered >= 0 ? root.hovered : root.pickedAt >= 0 ? root.pickedAt : root.own !== "" && root.chosen === root.own ? root.starters.length : 0

    CustomText {
        id: title
        content: "Which wallpaper?"
        size: 22
        weight: 600
    }

    Row {
        id: strip

        readonly property int count: root.starters.length + 1
        readonly property real unit: (strip.width - strip.spacing * (strip.count - 1)) / (strip.count + 0.7)

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 16
            bottom: parent.bottom
        }
        spacing: 10

        Repeater {
            model: root.starters.length + 1

            Item {
                id: tile

                required property int index
                readonly property bool mine: tile.index === root.starters.length
                readonly property string path: tile.mine ? root.own : root.starters[tile.index].path
                readonly property bool on: tile.path !== "" && tile.path === root.chosen

                width: strip.unit * (root.grown === tile.index ? 1.7 : 1)
                height: strip.height

                Behavior on width { SpatialAnim {} }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    radius: 28
                    color: Colors.surfaceContainerHighest
                    border.width: tile.on ? 4 : 0
                    border.color: Colors.primary
                }

                RoundedImage {
                    anchors.fill: parent
                    anchors.margins: tile.on ? 8 : 0
                    radius: tile.on ? 20 : 28
                    source: tile.path
                    sourceSize: Qt.size(0, 720)
                }

                Column {
                    anchors.centerIn: parent
                    visible: tile.path === ""
                    spacing: 8

                    MaterialIconSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: "add_photo_alternate"
                        iconSize: 34
                        customColor: Colors.primary
                    }

                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: "My own"
                        size: 15
                        weight: 500
                    }
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    visible: tile.path !== ""
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                        margins: 16
                    }
                    width: name.implicitWidth + 24
                    height: 32
                    radius: 16
                    color: tile.on ? Colors.primary : Colors.surfaceContainer

                    CustomText {
                        id: name
                        anchors.centerIn: parent
                        content: tile.mine ? "My own" : root.starters[tile.index].name
                        size: 14
                        weight: 500
                        customColor: tile.on ? Colors.primaryText : Colors.surfaceText
                    }
                }

                RippleEffect {
                    anchors.fill: parent
                    radius: 28
                    onContainsMouseChanged: {
                        if (containsMouse)
                            root.hovered = tile.index
                        else if (root.hovered === tile.index)
                            root.hovered = -1
                    }
                    onClicked: {
                        if (tile.mine)
                            root.browse()
                        else
                            root.picked(tile.path)
                    }
                }
            }
        }
    }
}
