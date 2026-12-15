import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysDisk"
    tile: Qt.size(WidgetSizes.span(3), WidgetSizes.span(1))
    defaultPos: Qt.point(1355, 55)
    resizable: true
    readonly property bool narrow: width < 300
    minSpan: Qt.size(2, 1)
    maxSpan: Qt.size(6, 1)
    backdropRadius: height / 2

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        anchors.fill: parent
        radius: height / 2

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: track
            anchors.fill: parent
            anchors.margins: 16
            radius: height / 2
            color: Colors.surfaceContainerHigh

            readonly property real thumbSize: height - 12
            readonly property real thumbX: 6 + sys.disk / 100 * (width - thumbSize - 12)
            readonly property real fillW: thumbX + thumbSize + 6
            readonly property bool inside: fillW - thumbSize - 12 >= labels.implicitWidth + 28
            readonly property bool fits: inside || width - fillW - 36 >= labels.implicitWidth

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: track.fillW
                height: parent.height
                radius: height / 2
                color: Colors.primaryContainer

                Behavior on width { SpatialAnim {} }
            }

            Column {
                id: labels
                x: track.inside ? 22 : track.fillW + 12
                opacity: track.fits ? 1 : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                CustomText {
                    content: Math.round(sys.diskFree) + (root.narrow ? " GB" : " GB free")
                    size: 15
                    weight: 600
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceText
                }
                CustomText {
                    visible: !root.narrow
                    content: Math.round(sys.diskUsed) + " of " + Math.round(sys.diskTotal) + " GB used"
                    size: 12
                    customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceVariantText
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                x: track.thumbX
                anchors.verticalCenter: parent.verticalCenter
                width: track.thumbSize
                height: width
                radius: width / 2
                color: Colors.primary

                Behavior on x { SpatialAnim {} }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: "hard_drive"
                    iconSize: 24
                    fill: 1
                    customColor: Colors.primaryText
                }
            }

            CustomText {
                visible: track.inside && track.width - track.fillW >= implicitWidth + 16
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                content: sys.disk + "%"
                size: 13
                weight: 600
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
