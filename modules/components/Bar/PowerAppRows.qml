pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.customComponents

Column {
    id: root

    property var apps: []
    property color ink
    readonly property int shown: Math.min(2, root.apps.length)
    readonly property bool more: root.apps.length > 2

    spacing: 3

    Repeater {
        model: root.shown

        delegate: Rectangle {
            id: row

            required property int index
            readonly property bool rest: row.index === 1 && root.more
            readonly property var items: row.rest ? root.apps.slice(1) : root.apps.slice(row.index, row.index + 1)
            readonly property bool first: row.index === 0
            readonly property bool last: row.index === root.shown - 1

            width: root.width
            height: 40
            color: Qt.alpha(root.ink, 0.13)
            topLeftRadius: row.first ? 16 : 8
            topRightRadius: row.first ? 16 : 8
            bottomLeftRadius: row.last ? 16 : 8
            bottomRightRadius: row.last ? 16 : 8

            Row {
                id: icons
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: Math.min(3, row.items.length)

                    delegate: Image {
                        required property int index
                        width: 20
                        height: 20
                        sourceSize: Qt.size(40, 40)
                        mipmap: true
                        asynchronous: true
                        source: row.items[index]?.icon ?? ""
                    }
                }
            }

            CustomText {
                id: title
                anchors.verticalCenter: parent.verticalCenter
                x: icons.x + icons.width + 10
                width: Math.min(implicitWidth, row.width - x - 12)
                content: row.rest ? row.items.map(a => a.name).join(", ") : row.items[0]?.name ?? ""
                size: 14
                weight: 500
                customColor: root.ink
            }

            CustomText {
                visible: !row.rest && width > 24
                anchors.baseline: title.baseline
                x: title.x + title.width + 8
                width: Math.max(0, row.width - x - 12)
                content: row.items[0]?.note ?? ""
                size: 12
                weight: 400
                opacity: 0.8
                customColor: root.ink
            }
        }
    }
}
