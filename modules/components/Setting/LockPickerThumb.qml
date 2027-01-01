import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.LockScreen as L

Item {
    id: thumb

    property var entry: ({})
    property bool greeter: false
    property bool current: false
    property bool wanted: false
    property bool named: true
    property real fullWidth: 150
    property real pictureHeight: 82
    readonly property bool loaded: scene.status === Loader.Ready

    signal clicked()

    ClippingRectangle {
        id: pic
        width: Math.round(thumb.width)
        height: thumb.pictureHeight
        radius: thumb.current || area.containsMouse ? 22 : 14
        color: Colors.surfaceContainerHighest

        Behavior on radius { SpatialAnim { speed: "fast" } }

        Item {
            width: Math.max(thumb.fullWidth, thumb.width, Math.ceil(thumb.pictureHeight * 16 / 9))
            height: width * 0.5625
            x: Math.round(-(width - pic.width) * (thumb.entry.aim ?? 0.5))
            y: Math.round((pic.height - height) / 2)
            opacity: thumb.loaded ? 1 : 0
            enabled: false

            Behavior on opacity { EffectsAnim {} }

            Loader {
                id: scene
                anchors.fill: parent
                asynchronous: true
                active: thumb.wanted
                sourceComponent: L.LockPreview {
                    layoutStyle: thumb.entry.value ?? "veil"
                    greeter: thumb.greeter
                }
            }
        }
    }

    CustomText {
        width: parent.width
        y: thumb.pictureHeight + 8
        visible: thumb.named || thumb.current
        content: thumb.entry.label ?? ""
        size: 12
        weight: thumb.current ? 600 : 400
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        customColor: thumb.current ? Colors.primary : Colors.surfaceVariantText
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: thumb.clicked()
    }
}
