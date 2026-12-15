import QtQuick
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    required property SetupRunner runner

    radius: 20
    color: Colors.surfaceContainerLowest

    ListView {
        id: list

        property bool follow: true

        anchors.fill: parent
        anchors.margins: 14
        clip: true
        spacing: 1
        boundsBehavior: Flickable.StopAtBounds
        model: root.runner.log

        onCountChanged: if (list.follow) Qt.callLater(list.positionViewAtEnd)
        onContentYChanged: {
            if (list.moving || list.dragging)
                list.follow = list.atYEnd
        }
        onMovementEnded: list.follow = list.atYEnd

        delegate: Text {
            required property string line
            required property string kind

            width: ListView.view.width
            text: line
            font.family: "monospace"
            font.pixelSize: 12
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            color: kind === "ok" ? Colors.primary : kind === "err" ? Colors.error : Colors.surfaceVariantText
        }
    }

    CustomText {
        anchors.centerIn: parent
        visible: root.runner.log.count === 0
        content: "Nothing yet"
        size: 13
        weight: 400
        customColor: Colors.outline
    }
}
