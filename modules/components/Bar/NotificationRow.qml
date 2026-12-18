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
    readonly property bool sharedRow: row.canReply ? false : row.appActs.length <= 1
    readonly property var utils: [
        { kind: "copy", label: row.copied ? "Copied" : "Copy", icon: row.copied ? "check" : "content_copy" },
        { kind: "dismiss", label: "Dismiss", icon: "close" }
    ]
    readonly property string clock: {
        const d = new Date(row.notifData?.arrivalTimestamp ?? Date.now())
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
    }
    readonly property string flatBody: (row.notifData?.body ?? "").replace(/\s+/g, " ")

    property real ex: 0
    onIsExtendedChanged: {
        exAnim.stop()
        exAnim.to = row.isExtended ? 1 : 0
        exAnim.duration = M3Motion.scaled(row.isExtended ? 440 : 320)
        exAnim.start()
    }
    NumberAnimation {
        id: exAnim
        target: row
        property: "ex"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
    }
    readonly property real cFade: 1 - row.ramp(0, 0.25)
    readonly property real fullIn: row.ramp(0, 0.15)
    readonly property real lineOut: 1 - row.ramp(0.15, 0.3)
    readonly property real footIn: row.ramp(0.45, 0.9)

    readonly property int colX: row.iconColumn ? 46 : 0
    readonly property int wideW: Math.max(1, Math.floor(row.width) - row.colX)
    readonly property int colW: Math.max(1, row.wideW - 34)
    readonly property int bodyLine: Math.round(19 * Appearance.fontScale)
    readonly property int titleY: Math.round(compact.y + cText.y + cHead.y + cSum.y)
    readonly property int bodyY: Math.round(compact.y + cText.y + cBody.y) - row.bodyLead
    readonly property int bodyLead: Math.max(0, Math.ceil((row.bodyLine - cBody.height) / 2))
    readonly property int titleGrow: Math.max(0, Math.round(fullTitle.height - cSum.height))
    readonly property int titleShift: Math.round(row.titleGrow * row.ex)
    readonly property int textEnd: row.hasBody ? row.bodyY + row.titleGrow + Math.ceil(fullBody.height)
                                               : row.titleY + Math.ceil(fullTitle.height)
    readonly property int progEnd: row.textEnd + (progress.value >= 0 ? 6 + Math.ceil(progress.height) : 0)
    readonly property int heroH: Math.min(170, Math.round(row.wideW * 0.56))
    readonly property int heroEnd: row.progEnd + (row.bigImage ? 8 + row.heroH : 0)
    readonly property int metaY: row.heroEnd + 6
    readonly property int footY: row.metaY + Math.ceil(meta.height) + 8
    readonly property int openHeight: row.footY + Math.ceil(foot.implicitHeight) + 2

    function ramp(a, b) {
        return Math.max(0, Math.min(1, (row.ex - a) / (b - a)))
    }

    function lerp(a, b, k) {
        return a + (b - a) * k
    }

    readonly property bool replyLive: row.canReply && row.isExtended
    property bool replyCounted: false
    onReplyLiveChanged: row.syncReply()
    Component.onCompleted: {
        row.ex = row.isExtended ? 1 : 0
        row.syncReply()
    }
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

    implicitHeight: Math.round(row.lerp(row.lerp(compact.implicitHeight, line.implicitHeight, row.lineT), row.openHeight, row.ex))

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
                size: 13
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
                    size: 13
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Item {
                    id: cProg
                    visible: progress.value >= 0
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.preferredHeight: progress.implicitHeight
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

        CustomText {
            x: Math.round(row.lerp(row.colX, line.x + lSum.x, row.lineT))
            y: Math.round(row.lerp(row.titleY, line.y + lSum.y, row.lineT))
            width: Math.max(0, Math.round(row.lerp(cSum.width, lSum.width, row.lineT)))
            opacity: row.lineOut
            content: row.notifData?.summary ?? ""
            size: 13
            weight: 700
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        Item {
            x: row.colX
            y: row.titleY
            width: row.colW
            height: Math.ceil(cSum.height) + row.titleShift
            clip: row.titleGrow > 0 && row.ex < 1

            CustomText {
                id: fullTitle
                width: parent.width
                opacity: row.fullIn
                content: row.notifData?.summary ?? ""
                size: 13
                weight: 700
                wrapMode: Text.Wrap
                maximumLineCount: 4
            }
        }

        CustomText {
            readonly property real u: 1 - row.lineT
            visible: row.hasBody
            x: Math.round(row.lerp(line.x + lBody.x, row.colX, u * u))
            y: Math.round(row.lerp(line.y + lSum.y - row.bodyLead, row.bodyY, Math.sqrt(u))) + row.titleShift
            width: Math.max(0, Math.round(row.lerp(cBody.width, lBody.width, row.lineT)))
            opacity: row.lineOut
            content: row.flatBody
            size: 13
            customColor: Colors.surfaceVariantText
            elide: Text.ElideRight
            maximumLineCount: 1
            lineHeightMode: Text.FixedHeight
            lineHeight: row.bodyLine
        }

        CustomText {
            id: fullBody
            visible: row.hasBody
            x: row.colX
            y: row.bodyY + row.titleShift
            width: row.colW
            opacity: row.fullIn
            content: row.notifData?.body ?? ""
            size: 13
            customColor: Colors.surfaceVariantText
            wrapMode: Text.Wrap
            lineHeightMode: Text.FixedHeight
            lineHeight: row.bodyLine
        }

        NotifProgress {
            id: progress
            x: row.colX
            y: Math.round(row.lerp(compact.y + cText.y + cProg.y, row.textEnd + 6, row.ex))
            width: cText.width
            opacity: 1 - row.lineT
            notif: row.notifData
        }

        CustomText {
            id: meta
            x: row.colX
            y: row.metaY
            width: row.colW
            opacity: row.footIn
            content: (row.showAppName && (row.notifData?.appName ?? "") !== "" ? row.notifData.appName + " · " : "") + row.clock
            size: 11
            weight: 500
            customColor: Colors.outline
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        ColumnLayout {
            id: foot
            x: row.colX
            y: row.footY
            width: row.wideW
            spacing: 6
            opacity: row.footIn
            enabled: row.isExtended

            GridLayout {
                visible: row.hasActions && !row.sharedRow
                Layout.fillWidth: true
                columns: row.appActs.length > 3 ? 2 : Math.max(1, row.appActs.length)
                columnSpacing: 6
                rowSpacing: 6

                Repeater {
                    model: row.sharedRow ? [] : row.appActs

                    delegate: NotificationAction {
                        required property var modelData
                        required property int index
                        primary: index === 0 && !row.canReply
                        Layout.preferredWidth: row.appActs.length > 3 ? 10 : primary ? 16 : 10
                        label: modelData.label
                        onTriggered: row.runAction(modelData)
                    }
                }
            }

            RowLayout {
                visible: row.canReply
                Layout.fillWidth: true
                spacing: 6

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

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: row.sharedRow ? row.appActs : []

                    delegate: NotificationAction {
                        required property var modelData
                        primary: true
                        label: modelData.label
                        onTriggered: row.runAction(modelData)
                    }
                }

                Repeater {
                    model: 2

                    delegate: NotificationAction {
                        required property int index
                        readonly property var util: row.utils[index]
                        label: util.label
                        icon: util.icon
                        onTriggered: row.runAction(util)
                    }
                }
            }
        }

        ClippingRectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: row.bigImage
            x: Math.round(row.lerp(compact.x + thumbSlot.x, row.colX, row.ex))
            y: Math.round(row.lerp(compact.y + thumbSlot.y, row.progEnd + 8, row.ex))
            width: Math.round(row.lerp(40, row.wideW, row.ex))
            height: Math.round(row.lerp(40, row.heroH, row.ex))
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
            x: Math.round(compact.x + cChev.x)
            y: Math.round(compact.y + cChev.y)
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
                renderType: Text.QtRendering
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
