import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

RowLayout {
    id: root

    required property var wx
    property string trailing: ""
    property string trailingIcon: ""
    property bool showBadge: true
    readonly property real unit: root.height / 40
    readonly property bool roomy: root.width >= 230 * root.unit

    spacing: 6 * root.unit

    WeatherTileBadge {
        visible: root.showBadge
        wx: root.wx
        Layout.preferredWidth: root.height
        Layout.preferredHeight: root.height
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16 * root.unit
        color: Colors.secondaryContainer

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14 * root.unit
            anchors.rightMargin: 14 * root.unit
            spacing: 8 * root.unit

            CustomText {
                content: root.wx.ready ? root.wx.now + "°" : "--°"
                size: Math.round(16 * root.unit)
                weight: 700
                customColor: Colors.secondaryContainerText
            }

            CustomText {
                Layout.fillWidth: true
                content: !root.roomy ? "" : root.wx.ready ? root.wx.desc : ServiceWeather.emptyText
                size: Math.round(13 * root.unit)
                weight: 400
                elide: Text.ElideRight
                customColor: Qt.alpha(Colors.secondaryContainerText, 0.75)
            }

            MaterialIconSymbol {
                visible: root.trailingIcon !== ""
                content: root.trailingIcon
                iconSize: Math.round(14 * root.unit)
                fill: 1
                customColor: Qt.alpha(Colors.secondaryContainerText, 0.75)
            }

            CustomText {
                visible: root.trailing !== ""
                content: root.trailing
                size: Math.round(12 * root.unit)
                weight: 500
                customColor: Qt.alpha(Colors.secondaryContainerText, 0.75)
            }
        }
    }
}
