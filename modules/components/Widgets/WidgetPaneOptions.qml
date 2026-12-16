import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.utils
import qs.modules.customComponents
import qs.modules.components.Edit

EditSurfacePane {
    id: pane

    required property Item host
    property real maxHeight: 600

    mode: "options"
    radius: 28
    implicitWidth: 340
    implicitHeight: Math.min(pane.maxHeight, head.implicitHeight + 14 + optBody.implicitHeight + 32)

    RowLayout {
        id: head
        x: 16
        y: 16
        width: pane.implicitWidth - 32
        spacing: 6

        EditPill {
            box: 34
            icon: "arrow_back"
            tip: "Back · Esc"
            onClicked: pane.host.pop = ""
        }
        CustomText {
            Layout.fillWidth: true
            content: "Options"
            size: 15
            weight: 600
        }
    }

    Flickable {
        id: optFlick
        x: 16
        y: head.y + head.height + 14
        width: pane.implicitWidth - 32
        height: pane.implicitHeight - optFlick.y - 16
        clip: true
        contentWidth: width
        contentHeight: optBody.implicitHeight
        ScrollBar.vertical: CustomScrollBar {}

        ColumnLayout {
            id: optBody
            width: optFlick.width
            spacing: 10

            Loader {
                Layout.fillWidth: true
                active: pane.active
                visible: active
                sourceComponent: pane.host.target ? pane.host.target.optionsComponent : null
            }
        }
    }
}
