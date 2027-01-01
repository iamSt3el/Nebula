import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    property string picture: ""
    property var tints: null
    property string chosen: ""

    signal picked(string mode)

    CustomText {
        id: title
        content: "Dark or light?"
        size: 22
        weight: 600
    }

    Row {
        id: pair

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 16
            bottom: parent.bottom
        }
        spacing: 12

        Repeater {
            model: [{ mode: "dark", name: "Dark", icon: "dark_mode" }, { mode: "light", name: "Light", icon: "light_mode" }]

            Rectangle {
                id: tile

                required property var modelData
                readonly property var tint: root.tints?.[tile.modelData.mode] ?? null
                readonly property bool same: root.chosen === tile.modelData.mode
                readonly property color ground: tile.tint?.surfaceContainer ?? (tile.same ? Colors.surfaceContainerHighest : Colors.inverseSurface)
                readonly property color ink: tile.tint?.surfaceText ?? (tile.same ? Colors.surfaceText : Colors.inverseSurfaceText)
                readonly property var dots: tile.tint ? [tile.tint.primary, tile.tint.secondaryContainer, tile.tint.tertiary]
                    : [tile.same ? Colors.primary : Colors.inversePrimary]

                width: (pair.width - pair.spacing) / 2
                height: pair.height
                radius: 28
                color: tile.ground

                RoundedImage {
                    id: view

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        bottom: label.top
                        margins: 12
                        bottomMargin: 14
                    }
                    radius: 18
                    source: root.picture
                    sourceSize: Qt.size(0, 480)
                }

                Rectangle {
                    anchors {
                        horizontalCenter: view.horizontalCenter
                        bottom: view.bottom
                        bottomMargin: 10
                    }
                    width: marks.width + 24
                    height: 34
                    radius: 17
                    color: tile.tint?.surface ?? tile.ground

                    Row {
                        id: marks

                        anchors.centerIn: parent
                        spacing: 8

                        Repeater {
                            model: tile.dots

                            Rectangle {
                                required property var modelData
                                width: 16
                                height: 16
                                radius: 8
                                color: modelData
                            }
                        }
                    }
                }

                Row {
                    id: label

                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                        bottomMargin: 18
                    }
                    spacing: 10

                    MaterialIconSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        content: tile.modelData.icon
                        iconSize: 24
                        fill: 1
                        customColor: tile.tint?.primary ?? tile.ink
                    }

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        content: tile.modelData.name
                        size: 18
                        weight: 600
                        customColor: tile.ink
                    }
                }

                RippleEffect {
                    anchors.fill: parent
                    radius: 28
                    onClicked: root.picked(tile.modelData.mode)
                }
            }
        }
    }
}
