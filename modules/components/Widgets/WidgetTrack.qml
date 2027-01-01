import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    id: track

    property bool portrait: false
    property bool downward: false
    property bool preferInside: true
    property real progress: 0
    property string title: ""
    property string sub: ""
    property string thumbIcon: ""
    property string thumbText: ""
    property int thumbIconSize: 24
    property string endIcon: ""
    property string endText: ""

    readonly property real along: track.portrait ? track.height : track.width
    readonly property real thumbSize: Math.min(track.width, track.height) - 12
    readonly property real thumbAt: 6 + Math.max(0, Math.min(1, track.progress)) * (track.along - track.thumbSize - 12)
    readonly property real filled: track.thumbAt + track.thumbSize + 6
    readonly property bool ended: track.endIcon !== "" || track.endText !== ""
    readonly property real insideRoom: track.thumbAt - (track.portrait ? 22 : 34)
    readonly property real outsideRoom: track.along - track.filled - (track.portrait ? (track.ended ? 44 : 26) : (track.ended ? 36 : 24))
    readonly property real titleLength: track.portrait ? titleText.implicitHeight : titleText.implicitWidth
    readonly property real fullLength: track.portrait ? titleText.implicitHeight + 2 + subText.implicitHeight
                                                      : Math.max(titleText.implicitWidth, subText.implicitWidth)
    readonly property real bestRoom: Math.max(track.insideRoom, track.outsideRoom)
    readonly property bool detailed: track.sub !== "" && track.bestRoom >= track.fullLength
    readonly property real labelLength: track.detailed ? track.fullLength : track.titleLength
    readonly property bool inside: track.preferInside ? track.insideRoom >= track.labelLength
                                                      : track.outsideRoom < track.labelLength
    readonly property real labelAt: track.inside ? (track.portrait ? 16 : 22) : track.filled + 12

    radius: Math.min(track.width, track.height) / 2
    color: Colors.surfaceContainerHigh

    Rectangle {
        y: track.portrait && !track.downward ? track.height - height : 0
        width: track.portrait ? track.width : track.filled
        height: track.portrait ? track.filled : track.height
        radius: Math.min(width, height) / 2
        color: Colors.primaryContainer
        Behavior on width { enabled: !track.portrait; SpatialAnim {} }
        Behavior on height { enabled: track.portrait; SpatialAnim {} }
    }

    Item {
        x: track.portrait ? 4 : track.labelAt
        y: !track.portrait ? (track.height - height) / 2
            : track.downward ? track.labelAt : track.height - track.labelAt - height
        width: track.portrait ? track.width - 8 : Math.max(titleText.implicitWidth, subText.implicitWidth)
        height: titleText.implicitHeight + (track.detailed ? 2 + subText.implicitHeight : 0)
        opacity: track.bestRoom >= track.titleLength ? 1 : 0

        CustomText {
            id: titleText
            width: parent.width
            horizontalAlignment: track.portrait ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: track.portrait ? Text.WordWrap : Text.NoWrap
            content: track.title
            size: track.portrait ? 14 : 15
            weight: 600
            customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceText
        }

        CustomText {
            id: subText
            y: titleText.implicitHeight + 2
            width: parent.width
            visible: track.detailed
            horizontalAlignment: track.portrait ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: track.portrait ? Text.WordWrap : Text.NoWrap
            content: track.sub
            size: track.portrait ? 11 : 12
            customColor: track.inside ? Colors.primaryContainerText : Colors.surfaceVariantText
        }
    }

    Rectangle {
        x: track.portrait ? 6 : track.thumbAt
        y: !track.portrait ? 6 : track.downward ? track.thumbAt : track.height - track.thumbAt - height
        width: track.thumbSize
        height: width
        radius: width / 2
        color: Colors.primary
        Behavior on x { SpatialAnim {} }
        Behavior on y { SpatialAnim {} }

        MaterialIconSymbol {
            anchors.centerIn: parent
            visible: track.thumbIcon !== ""
            content: track.thumbIcon
            iconSize: track.thumbIconSize
            fill: 1
            customColor: Colors.primaryText
        }

        CustomText {
            anchors.centerIn: parent
            visible: track.thumbText !== ""
            content: track.thumbText
            size: 14
            weight: 700
            customColor: Colors.primaryText
        }
    }

    MaterialIconSymbol {
        x: track.portrait ? (track.width - width) / 2 : track.width - width - 6
        y: !track.portrait ? (track.height - height) / 2 : track.downward ? track.height - height - 10 : 10
        visible: track.endIcon !== "" && track.along - track.filled >= (track.portrait ? 34 : 24)
        content: track.endIcon
        iconSize: 16
        fill: 1
        customColor: Colors.surfaceVariantText
    }

    CustomText {
        x: track.portrait ? (track.width - width) / 2 : track.width - width - 12
        y: !track.portrait ? (track.height - height) / 2 : track.downward ? track.height - height - 14 : 14
        visible: track.endText !== "" && track.inside
            && track.along - track.filled >= (track.portrait ? implicitHeight + 20 : implicitWidth + 16)
        content: track.endText
        size: 13
        weight: 600
        customColor: Colors.surfaceVariantText
    }
}
