import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "sysMixer"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(145, 605)

    SysNowData {
        id: sys
        preview: root.preview
    }

    WidgetCard {
        id: card
        anchors.fill: parent

        CustomText {
            x: root.px(18)
            y: root.px(14)
            content: "Threads"
            size: root.px(15)
            weight: 500
        }
        CustomText {
            anchors.right: parent.right
            anchors.rightMargin: root.px(18)
            y: root.px(16)
            visible: !root.compact
            content: sys.cores.length > 0 ? "busiest: " + (sys.topCore + 1) + " at " + sys.cores[sys.topCore] + "%" : ""
            size: root.px(12)
            customColor: Colors.surfaceVariantText
        }

        Item {
            id: deck
            x: root.px(18)
            y: root.px(46)
            width: parent.width - root.px(36)
            height: parent.height - root.px(46) - root.px(12)

            readonly property int count: Math.max(1, sys.cores.length)
            readonly property real colW: width / count
            readonly property real trackW: Math.max(6, Math.min(18, colW - root.px(10)))
            readonly property real handleW: Math.min(colW - 2, trackW + root.px(8))
            readonly property real travel: height - root.px(20) - root.px(12)

            Repeater {
                model: (sys.cores ?? []).length

                Item {
                    id: ch
                    readonly property int entry: (sys.cores ?? [])[ch.index] ?? 0
                    required property int index

                    readonly property bool peakCore: ch.index === sys.topCore
                    readonly property real loadH: Math.max(6, Math.round(deck.travel * ch.entry / 100))
                    readonly property real restH: Math.max(6, deck.travel - loadH)

                    x: ch.index * deck.colW
                    width: deck.colW
                    height: deck.height

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        width: deck.trackW
                        height: ch.restH
                        color: Colors.surfaceContainerHigh
                        topLeftRadius: width / 2
                        topRightRadius: width / 2
                        bottomLeftRadius: root.px(3)
                        bottomRightRadius: root.px(3)

                        Behavior on height { SpatialAnim {} }
                    }
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: ch.restH + root.px(4)
                        width: deck.handleW
                        height: root.px(4)
                        radius: root.px(2)
                        color: ch.peakCore ? Colors.surfaceText : Colors.surfaceVariantText

                        Behavior on y { SpatialAnim {} }
                    }
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: ch.restH + root.px(12)
                        width: deck.trackW
                        height: deck.travel - ch.restH
                        color: ch.peakCore ? Colors.primary : Colors.outline
                        topLeftRadius: root.px(3)
                        topRightRadius: root.px(3)
                        bottomLeftRadius: width / 2
                        bottomRightRadius: width / 2

                        Behavior on y { SpatialAnim {} }
                        Behavior on height { SpatialAnim {} }
                    }
                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        visible: deck.colW >= 16
                        content: ch.index + 1
                        size: root.px(11)
                        weight: 600
                        customColor: ch.peakCore ? Colors.primary : Colors.surfaceVariantText
                    }
                }
            }
        }
    }
}
