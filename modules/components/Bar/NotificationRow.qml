import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.services
import qs.modules.components.NotifKit

Item {
    id: row

    property var notifData: null
    property bool showIcon: true
    property bool reserveIconColumn: false
    property bool showAppName: true
    property bool isExtended: false
    property bool interactive: true
    property real lineT: 0

    readonly property bool hasBody: (row.notifData?.body ?? "").length > 0
    readonly property string imageSrc: IconUtil.imageSource(row.notifData?.image)
    readonly property bool hasImage: row.imageSrc !== "" && !row.imageSrc.startsWith("image://icon/")
    readonly property bool bigImage: row.hasImage && row.showIcon
    readonly property bool iconColumn: row.showIcon || row.reserveIconColumn
    readonly property bool canReply: row.notifData?.notification?.hasInlineReply ?? false
    readonly property var defaultAction: (row.notifData?.notification?.actions ?? []).find(a => a.identifier === "default") ?? null
    readonly property var appActs: {
        const out = []
        if (row.defaultAction)
            out.push({ label: "Open", act: row.defaultAction })
        for (const a of (row.notifData?.actions ?? []))
            out.push({ label: a.text ?? "", act: a })
        return out
    }
    readonly property bool hasActions: row.appActs.length > 0
    readonly property bool hasExtra: row.bigImage || row.hasActions || row.canReply
    readonly property string clock: {
        const d = new Date(row.notifData?.arrivalTimestamp ?? Date.now())
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
    }
    readonly property string flatBody: (row.notifData?.body ?? "").replace(/\s+/g, " ")

    property real ex: row.isExtended ? 1 : 0
    Behavior on ex {
        NumberAnimation {
            duration: M3Motion.container.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.container.curve
        }
    }
    readonly property real cFade: 1 - Math.min(1, row.ex / 0.3)
    readonly property real fFade: Math.max(0, Math.min(1, (row.ex - 0.3) / 0.45))
    readonly property real swapK: Math.max(0, Math.min(1, (row.ex - 0.35) / 0.3))

    function lerp(a, b, k) {
        return a + (b - a) * k
    }

    readonly property bool replyLive: row.canReply && row.isExtended
    property bool replyCounted: false
    onReplyLiveChanged: row.syncReply()
    Component.onCompleted: row.syncReply()
    Component.onDestruction: {
        if (row.replyCounted)
            GlobalStates.notifPanelReplies = Math.max(0, GlobalStates.notifPanelReplies - 1)
    }

    function syncReply() {
        if (row.replyLive === row.replyCounted)
            return
        row.replyCounted = row.replyLive
        GlobalStates.notifPanelReplies = Math.max(0, GlobalStates.notifPanelReplies + (row.replyLive ? 1 : -1))
    }

    function sendReply() {
        const text = replyInput.text.trim()
        const item = row.notifData
        if (text === "" || !item?.notification)
            return
        item.notification.sendInlineReply(text)
        replyInput.text = ""
        replyInput.focus = false
        ServiceNotification.removeNotification(item)
    }

    function runAction(entry) {
        const item = row.notifData
        if (entry.kind === "copy") {
            Quickshell.clipboardText = [item?.summary ?? "", item?.body ?? ""].filter(t => t !== "").join("\n")
            row.copied = true
            copiedTimer.restart()
            return
        }
        if (entry.kind !== "dismiss") {
            if (Features.genie) ServiceGenie.armNotif(row, item)
            entry.act.invoke()
        }
        ServiceNotification.removeNotification(item)
    }

    property bool copied: false
    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: row.copied = false
    }

    property string relativeTime: row.computeRelative(row.notifData?.arrivalTimestamp ?? Date.now())

    function computeRelative(ts) {
        var diff = Date.now() - ts
        var mins = Math.floor(diff / 60000)
        if (mins < 1)  return "now"
        if (mins < 60) return mins + "m"
        var hrs = Math.floor(mins / 60)
        if (hrs < 24)  return hrs + "h"
        return Math.floor(hrs / 24) + "d"
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: row.relativeTime = row.computeRelative(row.notifData?.arrivalTimestamp ?? Date.now())
    }

    function resolveSymbol(appIcon, appName) {
        const ic = (appIcon || "").toLowerCase()
        const ap = (appName || "").toLowerCase()
        if (ic.includes("camera-photo") || ap.includes("screenshot")) return "photo_camera"
        if (ic.includes("camera-video") || ap.includes("record"))     return "screen_record"
        if (ic.includes("dialog-error") || ic.includes("error"))      return "error_outline"
        if (ic.includes("bluetooth"))                                  return "bluetooth"
        if (ic.includes("network") || ic.includes("wifi"))            return "wifi"
        if (ic.includes("battery"))                                    return "battery_std"
        if (ic.includes("volume") || ic.includes("audio"))            return "volume_up"
        return ""
    }

    readonly property string symbol: row.resolveSymbol(row.notifData?.appIcon, row.notifData?.appName)
    readonly property bool usesSymbol: row.symbol !== ""

    implicitHeight: Math.round(row.lerp(row.lerp(compact.implicitHeight, line.implicitHeight, row.lineT), full.implicitHeight, row.ex))

    Item {
        id: swipe
        y: 0
        width: row.width
        height: row.height
        clip: true

        MouseArea {
            id: swipeArea
            anchors.fill: parent
            enabled: row.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            drag.target: swipe
            drag.axis: Drag.XAxis

            onPressed: event => {
                if (event.button === Qt.MiddleButton)
                    ServiceNotification.removeNotification(row.notifData)
            }
            onReleased: {
                if (Math.abs(swipe.x) < row.width * 0.35)
                    swipe.x = 0
                else
                    ServiceNotification.removeNotification(row.notifData)
            }
            onClicked: event => {
                if (event.button === Qt.LeftButton && Math.abs(swipe.x) < 4)
                    row.isExtended = !row.isExtended
            }
        }

        Behavior on x {
            enabled: !swipeArea.drag.active
            SpringAnimation {
                spring: Appearance.motion.swipeSpring
                damping: Appearance.motion.swipeDamping
                mass: Appearance.motion.swipeMass
                epsilon: 0.4
            }
        }

        opacity: 1 - Math.min(1, Math.abs(swipe.x) / (row.width || 1))

        RowLayout {
            id: line
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: row.iconColumn ? 46 : 0
            spacing: 5

            CustomText {
                id: lSum
                Layout.maximumWidth: line.width * 0.6
                opacity: 0
                content: row.notifData?.summary ?? ""
                size: 13
                weight: 700
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            CustomText {
                id: lBody
                Layout.fillWidth: true
                opacity: 0
                content: row.flatBody
                size: 12
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        RowLayout {
            id: compact
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 10

            Item {
                visible: row.iconColumn
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                Layout.alignment: Qt.AlignTop
            }

            ColumnLayout {
                id: cText
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                RowLayout {
                    id: cHead
                    Layout.fillWidth: true
                    spacing: 5

                    CustomText {
                        id: cSum
                        Layout.fillWidth: true
                        opacity: 0
                        content: row.notifData?.summary ?? ""
                        size: 13
                        weight: 700
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    CustomText {
                        opacity: row.cFade * (1 - row.lineT)
                        content: "·"
                        size: 11
                        customColor: Colors.outline
                    }

                    CustomText {
                        opacity: row.cFade * (1 - row.lineT)
                        content: row.relativeTime
                        size: 11
                        customColor: Colors.outline
                    }
                }

                CustomText {
                    id: cBody
                    Layout.fillWidth: true
                    visible: row.hasBody
                    opacity: 0
                    content: row.flatBody
                    size: 12
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                NotifProgress {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    opacity: row.cFade * (1 - row.lineT)
                    notif: row.notifData
                }
            }

            Item {
                id: thumbSlot
                visible: row.bigImage
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                id: cChev
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: row.showIcon ? 6 : 0
            }
        }

        ColumnLayout {
            id: full
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 0
            enabled: row.isExtended

            RowLayout {
                id: fRow
                Layout.fillWidth: true
                spacing: 10

                Item {
                    visible: row.iconColumn
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignTop
                }

                ColumnLayout {
                    id: fText
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1

                    RowLayout {
                        id: fHead
                        Layout.fillWidth: true
                        spacing: 5

                        CustomText {
                            id: fHeadText
                            Layout.fillWidth: !row.showAppName
                            opacity: row.showAppName ? row.fFade : 0
                            content: row.showAppName ? (row.notifData?.appName ?? "") : (row.notifData?.summary ?? "")
                            size: row.showAppName ? 11 : 13
                            weight: row.showAppName ? 500 : 700
                            customColor: Colors.outline
                            elide: Text.ElideRight
                            wrapMode: row.showAppName ? Text.NoWrap : Text.Wrap
                            maximumLineCount: 3
                        }

                        CustomText {
                            opacity: row.fFade
                            content: "·"
                            size: 11
                            customColor: Colors.outline
                        }

                        CustomText {
                            opacity: row.fFade
                            content: row.clock
                            size: 11
                            customColor: Colors.outline
                        }

                        Item { Layout.fillWidth: row.showAppName }
                    }

                    CustomText {
                        id: fSum
                        Layout.fillWidth: true
                        visible: row.showAppName
                        opacity: 0
                        content: row.notifData?.summary ?? ""
                        size: 13
                        weight: 700
                        wrapMode: Text.WordWrap
                    }

                    CustomText {
                        id: fBody
                        Layout.fillWidth: true
                        visible: row.hasBody
                        opacity: 0
                        content: row.notifData?.body ?? ""
                        size: 12
                        wrapMode: Text.WordWrap
                    }

                    NotifProgress {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        opacity: row.fFade
                        notif: row.notifData
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: row.showIcon ? 6 : 0
                    spacing: 2
                    opacity: row.fFade

                    Repeater {
                        model: [{ kind: "copy", icon: "content_copy" }, { kind: "dismiss", icon: "close" }]

                        delegate: Rectangle {
                            id: util
                            required property var modelData
                            width: 24
                            height: 24
                            radius: 12
                            color: utilHover.containsMouse ? Colors.surfaceContainerHighest : "transparent"
                            Behavior on color { EffectsColorAnim {} }

                            MaterialIconSymbol {
                                anchors.centerIn: parent
                                content: util.modelData.kind === "copy" && row.copied ? "check" : util.modelData.icon
                                iconSize: 15
                                customColor: utilHover.containsMouse ? Colors.surfaceText : Colors.surfaceVariantText
                            }

                            MouseArea {
                                id: utilHover
                                anchors.fill: parent
                                anchors.margins: -2
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.runAction(util.modelData)
                            }
                        }
                    }
                }

                Item {
                    id: fChev
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: row.showIcon ? 6 : 0
                }
            }

            ColumnLayout {
                id: extraCol
                visible: row.hasExtra
                Layout.fillWidth: true
                Layout.topMargin: 10
                Layout.bottomMargin: 2
                spacing: 10

                Item {
                    id: heroSlot
                    visible: row.bigImage
                    Layout.fillWidth: true
                    Layout.leftMargin: row.iconColumn ? 46 : 0
                    Layout.preferredHeight: Math.min(170, Math.round((extraCol.width - (row.iconColumn ? 46 : 0)) * 0.56))
                }

                RowLayout {
                    visible: row.hasActions
                    Layout.fillWidth: true
                    spacing: 3
                    opacity: row.fFade
                    transform: Translate { y: 8 * (1 - row.fFade) }

                    Repeater {
                        model: row.appActs

                        delegate: Rectangle {
                            id: actionBtn
                            required property var modelData
                            required property int index
                            readonly property bool primary: actionBtn.index === 0 && !row.canReply
                            readonly property real startR: actionBtn.index === 0 ? 18 : 6
                            readonly property real endR: actionBtn.index === row.appActs.length - 1 ? 18 : 6
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 36
                            topLeftRadius: actionBtn.startR
                            bottomLeftRadius: actionBtn.startR
                            topRightRadius: actionBtn.endR
                            bottomRightRadius: actionBtn.endR
                            color: actionBtn.primary
                                ? (actionHover.containsMouse ? Qt.lighter(Colors.primary, 1.08) : Colors.primary)
                                : actionHover.containsMouse ? Qt.lighter(Colors.surfaceContainerHighest, 1.18) : Colors.surfaceContainerHighest
                            Behavior on color { EffectsColorAnim {} }

                            CustomText {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                content: actionBtn.modelData.label
                                size: 12
                                weight: 600
                                elide: Text.ElideRight
                                customColor: actionBtn.primary ? Colors.primaryText : Colors.surfaceText
                            }

                            MouseArea {
                                id: actionHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.runAction(actionBtn.modelData)
                            }
                        }
                    }
                }

                RowLayout {
                    visible: row.canReply
                    Layout.fillWidth: true
                    spacing: 6
                    opacity: row.fFade
                    transform: Translate { y: 8 * (1 - row.fFade) }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 20
                        color: Colors.surfaceContainerHighest
                        border.width: replyInput.activeFocus ? 2 : 0
                        border.color: Colors.primary

                        CustomText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            visible: replyInput.text === ""
                            content: row.notifData?.notification?.inlineReplyPlaceholder || ("Reply to " + (row.notifData?.summary ?? ""))
                            size: 12
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            customColor: Colors.outline
                        }

                        TextInput {
                            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                            id: replyInput
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: Colors.surfaceText
                            selectionColor: Colors.primary
                            selectedTextColor: Colors.primaryText
                            selectByMouse: true
                            font.family: cSum.font.family
                            font.pixelSize: 13
                            onAccepted: row.sendReply()
                            Keys.onEscapePressed: replyInput.focus = false
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 14
                        color: replyInput.text.trim() !== "" ? Colors.primary : Colors.surfaceContainerHighest
                        Behavior on color { EffectsColorAnim {} }

                        MaterialIconSymbol {
                            anchors.centerIn: parent
                            content: "send"
                            iconSize: 18
                            customColor: replyInput.text.trim() !== "" ? Colors.primaryText : Colors.surfaceVariantText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.sendReply()
                        }
                    }
                }
            }
        }

        Item {
            visible: row.iconColumn && opacity > 0.001
            opacity: 1 - row.lineT
            width: 36
            height: 36

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                visible: row.showIcon
                radius: 18
                color: row.usesSymbol ? Colors.primaryContainer
                                      : Qt.alpha(Colors.primary, 0.12)

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: row.symbol
                    iconSize: 19
                    customColor: Colors.primaryContainerText
                    visible: row.usesSymbol
                }

                Image {
                    id: appIconImage
                    anchors.fill: parent
                    anchors.margins: 6
                    source: row.usesSymbol ? "" : IconUtil.getIconPath(row.notifData?.appIcon ?? "")
                    sourceSize: Qt.size(24, 24)
                    fillMode: Image.PreserveAspectFit
                    visible: !row.usesSymbol && status === Image.Ready
                }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: "notifications"
                    iconSize: 17
                    customColor: Colors.primaryContainerText
                    visible: !row.usesSymbol && appIconImage.status !== Image.Ready
                }
            }

            Loader {
                anchors.fill: parent
                active: !row.showIcon && row.hasImage
                visible: active

                sourceComponent: ClippingRectangle {
                    radius: 18
                    color: Colors.surfaceContainerHighest

                    Image {
                        anchors.fill: parent
                        source: row.hasImage ? row.imageSrc : ""
                        sourceSize: Qt.size(72, 72)
                        asynchronous: row.imageSrc.startsWith("file:")
                        fillMode: Image.PreserveAspectCrop
                    }
                }
            }
        }

        Item {
            readonly property real fx: row.showAppName ? full.x + fRow.x + fText.x + fSum.x : full.x + fRow.x + fText.x + fHead.x + fHeadText.x
            readonly property real fy: row.showAppName ? full.y + fRow.y + fText.y + fSum.y : full.y + fRow.y + fText.y + fHead.y + fHeadText.y
            readonly property real fw: row.showAppName ? fSum.width : fHeadText.width
            readonly property real fh: row.showAppName ? fSum.height : fHeadText.height
            x: row.lerp(row.lerp(compact.x + cText.x + cHead.x + cSum.x, line.x + lSum.x, row.lineT), fx, row.ex)
            y: row.lerp(row.lerp(compact.y + cText.y + cHead.y + cSum.y, line.y + lSum.y, row.lineT), fy, row.ex)
            width: Math.max(0, row.lerp(row.lerp(cSum.width, lSum.width, row.lineT), fw, row.ex))
            height: row.lerp(cSum.height, fh, row.ex)

            CustomText {
                width: parent.width
                opacity: 1 - row.swapK
                content: row.notifData?.summary ?? ""
                size: 13
                weight: 700
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            CustomText {
                width: parent.width
                opacity: row.swapK
                content: row.notifData?.summary ?? ""
                size: 13
                weight: 700
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: row.showAppName ? 99 : 3
            }
        }

        Item {
            visible: row.hasBody
            clip: true
            readonly property real u: 1 - row.lineT
            x: row.lerp(row.lerp(line.x + lBody.x, compact.x + cText.x + cBody.x, u * u), full.x + fRow.x + fText.x + fBody.x, row.ex)
            y: row.lerp(row.lerp(line.y + lBody.y + (lSum.height - lBody.height) / 2, compact.y + cText.y + cBody.y, Math.sqrt(u)), full.y + fRow.y + fText.y + fBody.y, row.ex)
            width: Math.max(0, row.lerp(row.lerp(cBody.width, lBody.width, row.lineT), fBody.width, row.ex))
            height: row.lerp(cBody.height, fBody.height, row.ex)

            CustomText {
                width: parent.width
                opacity: 1 - row.swapK
                content: row.flatBody
                size: 12
                customColor: Colors.outline
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            CustomText {
                width: fBody.width
                opacity: row.swapK
                content: row.notifData?.body ?? ""
                size: 12
                customColor: Colors.outline
                wrapMode: Text.WordWrap
            }
        }

        ClippingRectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: row.bigImage
            x: row.lerp(compact.x + thumbSlot.x, full.x + extraCol.x + heroSlot.x, row.ex)
            y: row.lerp(compact.y + thumbSlot.y, full.y + extraCol.y + heroSlot.y, row.ex)
            width: row.lerp(40, heroSlot.width, row.ex)
            height: row.lerp(40, heroSlot.height, row.ex)
            radius: row.lerp(10, 14, row.ex)
            color: Colors.surfaceContainerHighest

            Image {
                anchors.fill: parent
                source: row.bigImage ? row.imageSrc : ""
                sourceSize: Qt.size(640, 360)
                asynchronous: row.imageSrc.startsWith("file:")
                fillMode: Image.PreserveAspectCrop
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: opacity > 0.001
            opacity: 1 - row.lineT
            x: row.lerp(compact.x + cChev.x, full.x + fRow.x + fChev.x, row.ex)
            y: row.lerp(compact.y + cChev.y, full.y + fRow.y + fChev.y, row.ex)
            width: 24
            height: 24
            radius: 12
            color: Colors.surfaceContainerHighest

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "keyboard_arrow_down"
                iconSize: 16
                customColor: Colors.surfaceVariantText
                rotation: 180 * row.ex
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -5
                cursorShape: Qt.PointingHandCursor
                onClicked: row.isExtended = !row.isExtended
            }
        }
    }
}
