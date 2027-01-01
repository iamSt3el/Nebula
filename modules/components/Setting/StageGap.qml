import QtQuick
import QtQuick.Layouts

Item {
    id: gap

    property bool slim: false

    Layout.fillWidth: true
    Layout.preferredHeight: gap.slim ? 4 : 10
}
