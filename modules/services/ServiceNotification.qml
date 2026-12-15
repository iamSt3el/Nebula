pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.modules.settings

Singleton {
    id: root

    property list<NotificationItem> allNotifications: []
    property var groupedNotifications: []         // list of NotificationGroup objects
    property list<NotificationItem> popups: allNotifications.filter(n => n.popup)
    property int notificationsNumber: allNotifications.length
    property bool muted: false
    property real muteUntil: 0
    property real seenAt: 0
    readonly property bool dnd: root.muted || (SettingsConfig.notifications?.doNotDisturb ?? false)

    property bool popupsPaused: false
    property var visibleSets: ({})
    property int _visibleKeys: 0
    readonly property var visiblePopups: {
        const keys = Object.keys(root.visibleSets)
        if (keys.length === 0)
            return null
        let out = []
        for (const k of keys)
            out = out.concat(root.visibleSets[k])
        return out
    }
    function newVisibleKey() {
        root._visibleKeys++
        return "v" + root._visibleKeys
    }
    function setVisible(key, items) {
        if (!key || (!items && root.visibleSets[key] === undefined))
            return
        const m = Object.assign({}, root.visibleSets)
        if (items)
            m[key] = items
        else
            delete m[key]
        root.visibleSets = m
    }
    property real lastSound: 0

    // Banners are held back while Do Not Disturb or game mode is on. Applied at
    // arrival rather than by filtering `popups`, so a notification that was
    // already on screen fades out on its own timer instead of reappearing when
    // the suppression lifts. Either way it still lands in the notification
    // center to be read later.
    readonly property bool _suppressPopups: (SettingsConfig.notifications?.doNotDisturb ?? false)
                                            || !(SettingsConfig.notifications?.showBanners ?? true)
                                            || ServiceGameMode.dndActive
                                            || GlobalStates.notificationCenterOpen

    Component.onCompleted: {
        const until = SettingsConfig.toggles?.notificationMutedUntil ?? 0
        const on = SettingsConfig.toggles?.notificationMuted ?? false
        const expired = on && until > 0 && until <= Date.now()
        root.muteUntil = expired ? 0 : until
        root.muted = on && !expired
    }
    onMutedChanged: root._saveMute()

    function _saveMute() {
        SettingsConfig.toggles = Object.assign({}, SettingsConfig.toggles, {
            notificationMuted: root.muted,
            notificationMutedUntil: root.muted ? root.muteUntil : 0
        })
    }

    function setDnd(on, until) {
        root.muteUntil = on ? (until ?? 0) : 0
        if (!on && (SettingsConfig.notifications?.doNotDisturb ?? false))
            SettingsConfig.notifications = Object.assign({}, SettingsConfig.notifications, { doNotDisturb: false })
        if (root.muted === on)
            root._saveMute()
        else
            root.muted = on
    }

    Timer {
        running: root.muted && root.muteUntil > 0
        interval: Math.max(1000, root.muteUntil - Date.now())
        onTriggered: root.setDnd(false)
    }

    function _playNotificationSound() {
        const p = SettingsConfig.notifications?.soundPath ?? ""
        const resolved = p !== "" ? p : "/usr/share/sounds/freedesktop/stereo/message.oga"
        if (Date.now() - root.lastSound < 800)
            return
        root.lastSound = Date.now()
        Quickshell.execDetached(["paplay", resolved])
    }

    signal arrived(var item)

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        inlineReplySupported: true

        onNotification: notif => {
            notif.tracked = true
            if ((SettingsConfig.notifications?.playSound ?? false) && !root.dnd)
                root._playNotificationSound()

            var item = notifComp.createObject(root, {
                popup: !root.muted && !root._suppressPopups,
                notification: notif
            })
            notif.closed.connect(() => root.removeNotification(item))

            root.allNotifications.push(item)
            root.allNotifications = root.allNotifications.slice()
            root.arrived(item)

            // Find existing group for this app
            var existingGroup = null
            for (var i = 0; i < root.groupedNotifications.length; i++) {
                if (root.groupedNotifications[i].appName === notif.appName) {
                    existingGroup = root.groupedNotifications[i]
                    break
                }
            }

            if (existingGroup) {
                existingGroup.notifications.push(item)
                existingGroup.notifications = existingGroup.notifications.slice()
                existingGroup.appIcon = notif.appIcon  // keep icon up-to-date
            } else {
                var group = groupComp.createObject(root, {
                    appName: notif.appName,
                    appIcon: notif.appIcon
                })
                group.notifications = [item]
                root.groupedNotifications.push(group)
                root.groupedNotifications = root.groupedNotifications.slice()
            }

            while (root.allNotifications.length > 100)
                root.removeNotification(root.allNotifications[0])
        }
    }

    function retire(item) {
        if (!item || item.retired)
            return false
        item.retired = true
        item.popup = false
        item.reaper.start()
        return true
    }

    component NotificationItem: QtObject {
        id: notifItem

        property bool popup
        required property Notification notification
        readonly property string id: notification?.id ?? ""
        readonly property string summary: notification?.summary ?? ""
        readonly property string body: notification?.body ?? ""
        readonly property string appIcon: notification?.appIcon ?? ""
        readonly property string appName: notification?.appName ?? ""
        readonly property string image: notification?.image ?? ""
        readonly property int urgency: notification?.urgency ?? NotificationUrgency.Normal
        readonly property bool isLow: urgency === NotificationUrgency.Low
        readonly property bool isNormal: urgency === NotificationUrgency.Normal
        readonly property bool isCritical: urgency === NotificationUrgency.Critical
        readonly property var actions: (notification?.actions ?? []).filter(a => a.identifier !== "default")
        readonly property real arrivalTimestamp: Date.now()

        property bool retired: false
        readonly property int progressValue: {
            const v = notifItem.notification?.hints?.value
            return typeof v === "number" && v >= 0 && v <= 100 ? Math.round(v) : -1
        }
        readonly property string progressDetail: String(notifItem.notification?.hints?.["x-nebula-detail"] ?? "")
        readonly property bool sticky: notifItem.progressValue >= 0
            || (notifItem.isCritical && (SettingsConfig.notifications?.urgentSticky ?? true))
        readonly property bool onScreen: root.visiblePopups === null || root.visiblePopups.indexOf(notifItem) >= 0
        readonly property real lifeMs: {
            const asked = notifItem.notification?.expireTimeout ?? 0
            if (asked > 0)
                return Math.max(2, Math.min(60, asked)) * 1000
            return Math.max(1, SettingsConfig.notifications?.popupTimeout ?? 5) * 1000
        }

        function repop() {
            if (notifItem.retired || root.muted || root._suppressPopups)
                return
            notifItem.popup = true
            if (!notifItem.sticky)
                notifItem.life.restart()
        }

        property Connections watch: Connections {
            target: notifItem.notification
            function onSummaryChanged() { notifItem.repop() }
            function onBodyChanged() { notifItem.repop() }
        }

        property Timer reaper: Timer {
            interval: 1200
            onTriggered: notifItem.notification?.dismiss()
        }

        property real progress: 0
        property NumberAnimation life: NumberAnimation {
            target: notifItem
            property: "progress"
            from: 0
            to: 1
            duration: notifItem.lifeMs
            running: !notifItem.sticky
            paused: running && (root.popupsPaused || (notifItem.popup && !notifItem.onScreen))
            onFinished: {
                notifItem.popup = false
                if (notifItem.notification?.transient ?? false)
                    root.removeNotification(notifItem)
            }
        }
    }

    // One group per unique appName. `notifications` holds items newest-last
    // so that reversing in the view shows newest-first.
    component NotificationGroup: QtObject {
        property string appName: ""
        property string appIcon: ""
        property var notifications: []        // NotificationItem[]
        property bool isExpanded: false
        readonly property int count: notifications.length
        // Latest notification (shown in collapsed header)
        readonly property var latest: notifications.length > 0
            ? notifications[notifications.length - 1] : null
    }

    function dismissPopups() {
        for (var i = 0; i < root.allNotifications.length; i++)
            root.allNotifications[i].popup = false
    }

    Connections {
        target: GlobalStates
        function onNotificationCenterOpenChanged() {
            if (GlobalStates.notificationCenterOpen)
                root.dismissPopups()
            else
                root.seenAt = Date.now()
        }
    }

    function clear() {
        for (const n of root.allNotifications)
            root.retire(n)
        root.allNotifications = []
        root.groupedNotifications = []
    }

    function removeNotification(notificationItem) {
        root.retire(notificationItem)
        var idx = root.allNotifications.indexOf(notificationItem)
        if (idx > -1) {
            root.allNotifications.splice(idx, 1)
            root.allNotifications = root.allNotifications.slice()
        }

        // Remove from its group; drop the group when it becomes empty
        for (var i = 0; i < root.groupedNotifications.length; i++) {
            var group = root.groupedNotifications[i]
            var ni = group.notifications.indexOf(notificationItem)
            if (ni > -1) {
                group.notifications.splice(ni, 1)
                if (group.notifications.length === 0) {
                    root.groupedNotifications.splice(i, 1)
                    root.groupedNotifications = root.groupedNotifications.slice()
                } else {
                    group.notifications = group.notifications.slice()
                }
                break
            }
        }
    }

    // Dismiss every notification in a group at once
    function removeGroup(group) {
        for (var j = group.notifications.length - 1; j >= 0; j--) {
            root.retire(group.notifications[j])
            var ni = root.allNotifications.indexOf(group.notifications[j])
            if (ni > -1)
                root.allNotifications.splice(ni, 1)
        }
        root.allNotifications = root.allNotifications.slice()

        var gi = root.groupedNotifications.indexOf(group)
        if (gi > -1) {
            root.groupedNotifications.splice(gi, 1)
            root.groupedNotifications = root.groupedNotifications.slice()
        }
    }

    function toggleMute() {
        root.setDnd(!root.muted)
    }

function sendNotification(summary, body, appName, appIcon, imagePath) {
    var cmd = [
        "notify-send",
        "--app-name", appName || "Quickshell",
        "--app-icon", appIcon || "dialog-information",
        summary,
        body || ""
    ]
    if (imagePath && imagePath.length > 0)
        cmd.splice(3, 0, "--icon", imagePath)
    notifSender.command = cmd
    notifSender.running = true
}

    Process {
        id: notifSender
    }

    Component {
        id: notifComp
        NotificationItem {}
    }

    Component {
        id: groupComp
        NotificationGroup {}
    }
}
