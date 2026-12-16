import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

ColumnLayout {
    id: pg

    property string name: ""
    property int depth: pg.name === "" ? 0 : 1
    property string back: ""
    property string title: ""
    property bool canReset: false
    property string resetLabel: "Reset"
    signal reset

    readonly property bool isEditPage: true
    readonly property Item pager: pg.parent && pg.parent.isEditPager === true ? pg.parent : null
    readonly property bool current: !!pg.pager && pg.pager.page === pg.name
    readonly property int side: !pg.pager ? 0
        : pg.current ? (pg.depth > pg.pager.fromDepth ? 1 : -1)
        : (pg.depth > pg.pager.depth ? 1 : -1)

    property real showT: pg.current ? 1 : 0
    Behavior on showT { SpatialAnim { speed: "default" } }

    width: pg.pager ? pg.pager.width : implicitWidth
    x: Math.round((1 - pg.showT) * pg.side * 36)
    opacity: pg.current ? Math.max(0, Math.min(1, (pg.showT - 0.35) / 0.65))
        : Math.max(0, Math.min(1, (pg.showT - 0.65) / 0.35))
    visible: pg.showT > 0.01
    enabled: pg.current
    spacing: 2

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        visible: pg.depth > 0
        spacing: 6

        EditPill {
            box: 36
            icon: "arrow_back"
            tip: "Back · Esc"
            onClicked: if (pg.pager) pg.pager.go(pg.back)
        }
        CustomText {
            Layout.fillWidth: true
            content: pg.title
            size: 16
            weight: 600
            elide: Text.ElideRight
        }
        EditPill {
            visible: pg.canReset
            box: 34
            icon: "restart_alt"
            label: pg.resetLabel
            onClicked: pg.reset()
        }
    }
}
