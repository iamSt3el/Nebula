import QtQuick
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupRunner runner
    property string headline: ""
    property string reason: ""
    property string advice: ""
    property string home: ""
    property bool canRetry: false

    signal closing()

    readonly property var lastLines: {
        const out = []
        for (let i = root.runner.log.count - 1; i >= 0 && out.length < 5; i--)
            out.unshift(root.runner.log.get(i).line)
        return out
    }

    CustomText {
        id: title
        width: parent.width
        content: root.headline
        size: 22
        weight: 600
        customColor: Colors.error
    }

    CustomText {
        id: why

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 10
        }
        wrapMode: Text.Wrap
        maximumLineCount: 3
        content: root.reason.split(root.home).join("~")
        size: 15
        weight: 400
    }

    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            top: why.bottom
            topMargin: 14
            bottom: tip.top
            bottomMargin: 14
        }
        visible: root.lastLines.length > 0
        radius: 16
        color: Colors.surfaceContainerLowest
        clip: true

        Column {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 14
            }
            spacing: 2

            Repeater {
                model: root.shown ? root.lastLines : []

                Text {
                    required property string modelData
                    width: parent.width
                    text: modelData
                    font.family: "monospace"
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    color: Colors.surfaceVariantText
                }
            }
        }
    }

    CustomText {
        id: tip

        anchors {
            left: parent.left
            right: parent.right
            bottom: buttons.top
            bottomMargin: 16
        }
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        content: root.advice
        size: 14
        weight: 400
        customColor: Colors.surfaceVariantText
    }

    Row {
        id: buttons

        anchors {
            left: parent.left
            bottom: parent.bottom
        }
        spacing: 10

        M3Button {
            visible: root.canRetry
            size: "small"
            label: "Try again"
            onClicked: root.runner.answer("r")
        }

        M3Button {
            visible: root.canRetry
            size: "small"
            variant: "tonal"
            label: "Skip this step"
            onClicked: root.runner.answer("i")
        }

        M3Button {
            visible: root.canRetry
            size: "small"
            variant: "text"
            label: "Stop here"
            onClicked: root.runner.answer("e")
        }

        M3Button {
            visible: !root.canRetry
            size: "small"
            label: "Close"
            onClicked: root.closing()
        }
    }
}
