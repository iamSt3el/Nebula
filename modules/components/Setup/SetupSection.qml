import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property string title: ""
    property string note: ""
    default property alias content: body.data

    radius: 20
    color: Colors.surfaceContainer
    implicitHeight: column.implicitHeight + 24

    ColumnLayout {
        id: column

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: 14
            rightMargin: 14
            topMargin: 12
        }
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            CustomText {
                Layout.fillWidth: true
                content: root.title
                size: 13
                weight: 500
                customColor: Colors.primary
            }

            CustomText {
                visible: root.note !== ""
                content: root.note
                size: 12
                weight: 400
                customColor: Colors.surfaceVariantText
            }
        }

        ColumnLayout {
            id: body

            Layout.fillWidth: true
            spacing: 2
        }
    }
}
