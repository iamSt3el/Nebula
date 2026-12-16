import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    required property QtObject info
    readonly property var corners: pane.info.corners
    readonly property real full: pane.info.full
    property bool linked: false

    function valueOf(k) {
        return pane.info.cornerValue(k)
    }

    function nudge(k, d) {
        const n = Math.max(0, Math.min(pane.full, pane.valueOf(k) + d))
        BarLayout.setBlockCorner(pane.host.selBlock, pane.linked ? "all" : k, n)
    }

    mode: "corners"
    radius: 26
    implicitWidth: 340
    implicitHeight: cornersCol.implicitHeight + 28

    ColumnLayout {
        id: cornersCol
        x: 14
        y: 14
        width: pane.implicitWidth - 28
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            EditKit.Pill {
                icon: "arrow_back"
                box: 30
                tip: "Back to the block"
                onClicked: pane.host.pop = "block"
            }
            CustomText {
                Layout.fillWidth: true
                content: "Each corner"
                size: 13
                weight: 600
            }
            EditKit.Pill {
                icon: pane.linked ? "link" : "link_off"
                box: 30
                tip: pane.linked ? "Changing one changes all" : "Corners change separately"
                lit: pane.linked
                onClicked: pane.linked = !pane.linked
            }
            EditKit.Pill {
                icon: "restart_alt"
                box: 30
                tip: "Back to the block's corners"
                usable: pane.info.customCorners
                onClicked: BarLayout.setBlockCorner(pane.host.selBlock, "all", null)
            }
        }

        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: 3
            rowSpacing: 8
            columnSpacing: 10

            EditCornerStep { key: "tl"; card: pane }
            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                Layout.rowSpan: 2
                Layout.alignment: Qt.AlignCenter
                implicitWidth: 64
                implicitHeight: 40
                readonly property real k: 40 / Math.max(1, pane.full * 2)
                color: Colors.secondaryContainer
                topLeftRadius: pane.valueOf("tl") * k
                topRightRadius: pane.valueOf("tr") * k
                bottomRightRadius: pane.valueOf("br") * k
                bottomLeftRadius: pane.valueOf("bl") * k
            }
            EditCornerStep { key: "tr"; card: pane }
            EditCornerStep { key: "bl"; card: pane }
            EditCornerStep { key: "br"; card: pane }
        }
    }
}
