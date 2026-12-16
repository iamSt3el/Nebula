pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

Item {
    id: compass

    property QtObject editor: null
    property Item drawerHost: null
    property bool live: false

    readonly property bool shown: compass.live && !!compass.editor && compass.editor.drawerMode === "" && compass.editor.mode === ""
        && compass.editor.selectedItem === "" && compass.editor.selectedBlock === "" && !compass.editor.panelStage
        && !EditSession.peek && BarLayout.gapDragT < 0.01

    property real showT: compass.shown ? 1 : 0
    Behavior on showT { SpatialAnim { speed: "fast" } }

    visible: compass.showT > 0.01
    opacity: compass.showT
    width: 300
    height: card.height

    function open(side, from) {
        if (!compass.editor)
            return
        if (compass.drawerHost) {
            if (side !== "")
                compass.drawerHost.edgeSide = side
            compass.drawerHost.tab = side === "" ? "general" : "edges"
        }
        compass.editor.drawerFrom = from
        compass.editor.drawerMode = "settings"
    }

    function countFor(side) {
        return BarLayout.allBlocks.filter(b => b.edge === side).length
    }

    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        blur: 28
        spread: 0
        offset.y: 10
        color: Qt.alpha(Colors.shadow ?? "#000000", 0.45)
        transform: Translate { y: card.lift }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: card
        readonly property real lift: (1 - compass.showT) * 12
        width: compass.width
        height: body.implicitHeight + 28
        radius: 28
        color: Colors.surfaceContainer
        transform: Translate { y: card.lift }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: body
            x: 14
            y: 14
            width: card.width - 28
            spacing: 10

            CustomText {
                Layout.leftMargin: 6
                Layout.topMargin: 4
                content: "Edges"
                size: 16
                weight: 600
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Repeater {
                    model: [
                        { side: "top", icon: "border_top", label: "Top" },
                        { side: "right", icon: "border_right", label: "Right" },
                        { side: "bottom", icon: "border_bottom", label: "Bottom" },
                        { side: "left", icon: "border_left", label: "Left" }
                    ]

                    EditListRow {
                        id: edgeRow
                        required property var modelData
                        readonly property bool off: BarLayout.edge(edgeRow.modelData.side).hidden === true
                        readonly property int count: compass.countFor(edgeRow.modelData.side)
                        icon: edgeRow.modelData.icon
                        label: edgeRow.modelData.label
                        value: edgeRow.off ? "Hidden" : edgeRow.count === 0 ? "Empty" : edgeRow.count === 1 ? "1 block" : edgeRow.count + " blocks"
                        nav: true
                        onClicked: compass.open(edgeRow.modelData.side, edgeRow.mapToItem(compass.parent, 0, 0, edgeRow.width, edgeRow.height))
                    }
                }
            }

            EditListRow {
                id: allRow
                icon: "border_outer"
                label: "All edges"
                accent: true
                nav: true
                onClicked: compass.open("", allRow.mapToItem(compass.parent, 0, 0, allRow.width, allRow.height))
            }
        }
    }
}
