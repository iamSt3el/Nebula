import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/material-shapes.js" as MatrialShapeFn

Item {
    id: root

    property real maxHeight: 640
    readonly property int count: ServiceNotification.allNotifications.length
    readonly property bool isEmpty: root.count === 0
    readonly property bool dnd: ServiceNotification.dnd
    readonly property real until: ServiceNotification.muteUntil
    readonly property string mode: !root.dnd ? "" : root.until <= 0 ? "on"
        : root.until === root.morning ? "morning" : "hour"

    property real morning: root.nextMorning()
    property bool counted: false
    property bool dndOpen: false
    property bool showAllOlder: false
    property bool ready: false
    property int joinTick: 0
    property real now: Date.now()
    property int openSeq: 0
    property bool clearing: false
    property real seenMark: 0
    signal collapseRow(var group)
    readonly property int shownRows: root.fresh.length + root.olderShown.length
    readonly property int olderCap: 4

    readonly property var sorted: {
        ServiceNotification.allNotifications.length
        return ServiceNotification.groupedNotifications.slice()
            .sort((a, b) => (b.latest?.arrivalTimestamp ?? 0) - (a.latest?.arrivalTimestamp ?? 0))
    }
    readonly property var fresh: root.sorted.filter(g => (g.latest?.arrivalTimestamp ?? 0) > root.seenMark)
    readonly property var older: root.sorted.filter(g => (g.latest?.arrivalTimestamp ?? 0) <= root.seenMark)
    readonly property int freshCount: root.fresh.reduce((n, g) => n + (g.notifications?.filter(x => (x.arrivalTimestamp ?? 0) > root.seenMark).length ?? 0), 0)

    property string dragSection: ""
    property int dragIndex: -1
    property real dragDistance: 0
    property var dismissTarget: null
    readonly property real dismissThreshold: Math.max(60, body.width * 0.32)
    property Item revealItem: null

    function beginDrag(section, i) {
        if (flingAnim.running)
            return
        root.dragSection = section
        root.dragIndex = i
    }

    function updateDrag(d) {
        if (!flingAnim.running)
            root.dragDistance = d
    }

    function endDrag() {
        if (flingAnim.running)
            return
        root.dragIndex = -1
        root.dragDistance = 0
    }

    function flingAway(section, i, group, toRight) {
        root.dragSection = section
        root.dragIndex = i
        root.dismissTarget = group
        flingAnim.to = toRight ? body.width + 48 : -(body.width + 48)
        flingAnim.restart()
    }

    function reveal(item) {
        root.revealItem = item
        revealTimer.restart()
    }

    NumberAnimation {
        id: flingAnim
        target: root
        property: "dragDistance"
        duration: Appearance.motion.spatialFast
        easing.type: Easing.InCubic
        onFinished: {
            const target = root.dismissTarget
            if (target)
                root.collapseRow(target)
            root.dismissTarget = null
            root.dragDistance = 0
            root.dragIndex = -1
        }
    }

    Timer {
        id: revealTimer
        interval: 380
        onTriggered: {
            const it = root.revealItem
            root.revealItem = null
            if (!it)
                return
            const bottom = it.mapToItem(listCol, 0, 0).y + it.height
            const maxY = Math.max(0, body.contentHeight - body.height)
            if (bottom > body.contentY + body.height)
                body.contentY = Math.min(maxY, bottom - body.height)
        }
    }
    readonly property var olderShown: root.showAllOlder ? root.older : root.older.slice(0, root.olderCap)

    readonly property real fixedHeight: 14 + header.implicitHeight + dndWrap.height + 12 + 12
    readonly property real listHeight: root.isEmpty ? 150
        : Math.min(Math.max(80, root.maxHeight - root.fixedHeight), listCol.implicitHeight)

    property real shownH: 150
    property bool wasEmpty: true
    property bool settling: false
    onListHeightChanged: {
        const crossed = root.isEmpty !== root.wasEmpty
        root.wasEmpty = root.isEmpty
        if (root.visible && (crossed || root.settling || heightFx.running)) {
            heightFx.stop()
            heightFx.from = root.shownH
            heightFx.to = root.listHeight
            heightFx.start()
        } else {
            root.shownH = root.listHeight
        }
    }
    NumberAnimation {
        id: heightFx
        target: root
        property: "shownH"
        duration: M3Motion.scaled(440)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
    }
    Timer {
        id: settleTimer
        interval: 700
        onTriggered: root.settling = false
    }

    property real countShow: root.count > 0 ? 1 : 0
    Behavior on countShow {
        enabled: root.visible
        NumberAnimation { duration: M3Motion.scaled(440); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
    }
    property int lastCount: 0
    onCountChanged: if (root.count > 0) root.lastCount = root.count
    readonly property string subText: root.freshCount === 0 ? "Nothing new"
        : root.freshCount === root.count ? "All new"
        : root.freshCount + " new, " + (root.count - root.freshCount) + " earlier"
    property string lastSub: ""
    onSubTextChanged: if (root.count > 0) root.lastSub = root.subText

    property real emptyShape: 1
    property real emptyIcon: 1
    property real emptyT1: 1
    property real emptyT2: 1
    onIsEmptyChanged: {
        if (root.isEmpty && root.visible)
            emptyFx.restart()
        else
            emptyFx.complete()
    }
    SequentialAnimation {
        id: emptyFx
        ScriptAction {
            script: {
                root.emptyShape = 0
                root.emptyIcon = 0
                root.emptyT1 = 0
                root.emptyT2 = 0
            }
        }
        PauseAnimation { duration: M3Motion.scaled(110) }
        ParallelAnimation {
            NumberAnimation { target: root; property: "emptyShape"; to: 1; duration: M3Motion.scaled(560); easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            SequentialAnimation {
                PauseAnimation { duration: M3Motion.scaled(100) }
                NumberAnimation { target: root; property: "emptyIcon"; to: 1; duration: M3Motion.scaled(460); easing.type: Easing.OutBack; easing.overshoot: 2 }
            }
            SequentialAnimation {
                PauseAnimation { duration: M3Motion.scaled(180) }
                NumberAnimation { target: root; property: "emptyT1"; to: 1; duration: M3Motion.scaled(420); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }
            SequentialAnimation {
                PauseAnimation { duration: M3Motion.scaled(240) }
                NumberAnimation { target: root; property: "emptyT2"; to: 1; duration: M3Motion.scaled(420); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }
        }
    }

    implicitWidth: 400
    implicitHeight: root.fixedHeight + root.shownH

    function nextMorning() {
        const d = new Date()
        d.setHours(8, 0, 0, 0)
        if (d.getTime() <= Date.now())
            d.setDate(d.getDate() + 1)
        return d.getTime()
    }

    function hhmm(ms) {
        const d = new Date(ms)
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
    }

    readonly property string status: {
        if (!root.dnd)
            return "Popups and sounds are on"
        if (root.until <= 0)
            return "Do Not Disturb is on until you turn it off"
        const sameDay = new Date(root.until).toDateString() === new Date().toDateString()
        return "Do Not Disturb until " + root.hhmm(root.until) + (sameDay ? "" : " tomorrow")
    }

    function pick(value) {
        root.morning = root.nextMorning()
        if (value === "off")
            ServiceNotification.setDnd(false)
        else if (value === "hour")
            ServiceNotification.setDnd(true, Date.now() + 3600000)
        else if (value === "morning")
            ServiceNotification.setDnd(true, root.morning)
        else
            ServiceNotification.setDnd(true, 0)
    }

    function syncCount() {
        const want = root.visible
        if (want === root.counted)
            return
        root.counted = want
        GlobalStates.notificationCenterCount += want ? 1 : -1
    }

    function clearAll() {
        if (root.clearing || root.count === 0)
            return
        clearTimer.interval = 220 + Math.max(0, root.shownRows - 1) * 35 + 40
        root.clearing = true
        clearTimer.restart()
    }

    function cascadeHead() {
        headFx.stop()
        root.headFade = 0
        root.headLift = 12
        headFx.start()
    }

    property real headFade: 1
    property real headLift: 0

    SequentialAnimation {
        id: headFx
        PauseAnimation { duration: 60 }
        ParallelAnimation {
            NumberAnimation { target: root; property: "headFade"; to: 1; duration: 320; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "headLift"; to: 0; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
        }
    }

    Timer {
        id: clearTimer
        onTriggered: {
            root.settling = true
            settleTimer.restart()
            ServiceNotification.clear()
            root.clearing = false
        }
    }

    onVisibleChanged: {
        root.syncCount()
        root.now = Date.now()
        if (root.visible) {
            readyTimer.restart()
            root.cascadeHead()
            root.openSeq++
        } else {
            heightFx.stop()
            root.shownH = root.listHeight
            root.wasEmpty = root.isEmpty
            emptyFx.complete()
            readyTimer.stop()
            root.ready = false
            root.dndOpen = false
            root.showAllOlder = false
        }
    }
    Connections {
        target: GlobalStates
        function onNotificationCenterOpenChanged() {
            if (GlobalStates.notificationCenterOpen)
                seenTimer.stop()
            else
                seenTimer.restart()
        }
    }

    Timer {
        id: seenTimer
        interval: 700
        onTriggered: root.seenMark = ServiceNotification.seenAt
    }

    Component.onCompleted: {
        root.lastCount = root.count
        root.lastSub = root.subText
        root.wasEmpty = root.isEmpty
        root.shownH = root.listHeight
        root.seenMark = ServiceNotification.seenAt
        root.morning = root.nextMorning()
        root.syncCount()
        readyTimer.restart()
        root.cascadeHead()
        Qt.callLater(() => root.openSeq++)
    }
    Component.onDestruction: if (root.counted) GlobalStates.notificationCenterCount--

    Timer {
        id: readyTimer
        interval: 450
        onTriggered: root.ready = true
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.visible
        onTriggered: root.now = Date.now()
    }

    RowLayout {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 14; leftMargin: 18; rightMargin: 12 }
        spacing: 0
        opacity: root.headFade
        transform: Translate { y: root.headLift }

        HeroTag { key: root.count > 0 ? "count" : "-"; item: bigCount; target: true }
        Item {
            visible: root.countShow > 0.001
            clip: true
            Layout.preferredWidth: Math.round((bigCount.implicitWidth + 4) * root.countShow)
            Layout.preferredHeight: Math.round(bigCount.implicitHeight * root.countShow)
            Layout.rightMargin: Math.round(8 * root.countShow)

            CustomText {
                id: bigCount
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                opacity: root.countShow
                content: String(root.count > 0 ? root.count : root.lastCount)
                size: 32
                family: SettingsConfig.general.displayFont || "Titan One"
                renderType: Text.QtRendering
                customColor: Colors.primary
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 8
            spacing: 0

            HeroTag { key: "bell"; item: notifTitle; target: true }
            CustomText {
                id: notifTitle
                Layout.fillWidth: true
                content: "Notifications"
                size: 17
                weight: 700
                elide: Text.ElideRight
            }

            CustomText {
                id: subLine
                visible: root.countShow > 0.001
                clip: true
                opacity: root.countShow
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(subLine.implicitHeight * root.countShow)
                content: root.count > 0 ? root.subText : root.lastSub
                size: 11
                weight: 500
                customColor: Colors.outline
                elide: Text.ElideRight
            }
        }

        Rectangle {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            radius: 18
            color: root.dnd ? Colors.primary
                 : root.dndOpen ? Colors.secondaryContainer
                 : dndMa.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.dnd ? "notifications_paused" : "bedtime"
                iconSize: 19
                fill: root.dnd ? 1 : 0
                customColor: root.dnd ? Colors.primaryText
                           : root.dndOpen ? Colors.secondaryContainerText : Colors.surfaceVariantText
            }

            MouseArea {
                id: dndMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    if (event.button === Qt.RightButton)
                        ServiceNotification.setDnd(!root.dnd, 0)
                    else
                        root.dndOpen = !root.dndOpen
                }
            }
        }

        Rectangle {
            visible: root.countShow > 0.001
            clip: true
            opacity: root.countShow
            Layout.preferredWidth: Math.round((clearText.implicitWidth + 28) * root.countShow)
            Layout.leftMargin: Math.round(8 * root.countShow)
            Layout.preferredHeight: 36
            radius: 18
            color: clearMa.containsMouse ? Qt.alpha(Colors.primary, 0.10) : Qt.alpha(Colors.primary, 0)
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            CustomText {
                id: clearText
                anchors.centerIn: parent
                content: "Clear all"
                size: 13
                weight: 600
                customColor: Colors.primary
            }

            MouseArea {
                id: clearMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.clearAll()
            }
        }
    }

    Item {
        id: dndWrap
        anchors { left: parent.left; right: parent.right; top: header.bottom; leftMargin: 12; rightMargin: 12 }
        height: root.dndOpen || root.dnd ? dndCol.implicitHeight + 12 : 0
        clip: true
        opacity: root.headFade
        Behavior on height { SpatialAnim { speed: "fast" } }

        ColumnLayout {
            id: dndCol
            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 12 }
            spacing: 8
            opacity: root.dndOpen || root.dnd ? 1 : 0
            Behavior on opacity { EffectsAnim { speed: "fast" } }

            CustomText {
                Layout.leftMargin: 6
                Layout.fillWidth: true
                content: root.status
                size: 11
                customColor: root.dnd ? Colors.primary : Colors.outline
                elide: Text.ElideRight
            }

            M3ButtonGroup {
                Layout.fillWidth: true
                fillWidth: true
                height: 34
                textSize: 12
                inactiveColor: Colors.surfaceContainerHigh
                model: [
                    { value: "off",     label: "Off" },
                    { value: "hour",    label: "1 hour" },
                    { value: "morning", label: "Until " + root.hhmm(root.morning) },
                    { value: "on",      label: "Until off" }
                ]
                activeCheck: value => value === (root.mode === "" ? "off" : root.mode)
                onSegmentClicked: value => root.pick(value)
            }
        }
    }

    Flickable {
        id: body
        anchors { left: parent.left; right: parent.right; top: dndWrap.bottom; topMargin: 12; leftMargin: 12; rightMargin: 12 }
        height: root.shownH
        contentWidth: width
        contentHeight: listCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: body.contentHeight > body.height + 0.5
        visible: !root.isEmpty

        ColumnLayout {
            id: listCol
            width: body.width
            spacing: 8

            SectionLabel {
                visible: root.fresh.length > 0
                content: "New"
            }

            Repeater {
                id: freshRep
                onItemAdded: root.joinTick++
                onItemRemoved: root.joinTick++
                model: ScriptModel { values: root.fresh }
                delegate: GroupRow {
                    section: "new"
                    order: index
                }
            }

            SectionLabel {
                visible: root.older.length > 0
                Layout.topMargin: root.fresh.length > 0 ? 10 : 0
                content: "Earlier"
            }

            Repeater {
                id: olderRep
                onItemAdded: root.joinTick++
                onItemRemoved: root.joinTick++
                model: ScriptModel { values: root.olderShown }
                delegate: GroupRow {
                    section: "earlier"
                    order: root.fresh.length + index
                }
            }

            Rectangle {
                visible: root.older.length > root.olderCap
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.preferredHeight: 36
                radius: 18
                color: moreMa.containsMouse ? Colors.surfaceContainer : Qt.alpha(Colors.surfaceContainer, 0)
                Behavior on color { EffectsColorAnim { speed: "fast" } }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialIconSymbol {
                        content: root.showAllOlder ? "expand_less" : "expand_more"
                        iconSize: 18
                        customColor: Colors.surfaceVariantText
                    }

                    CustomText {
                        content: root.showAllOlder ? "Show less" : (root.older.length - root.olderCap) + " more"
                        size: 12
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }

                MouseArea {
                    id: moreMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showAllOlder = !root.showAllOlder
                }
            }
        }
    }

    ColumnLayout {
        anchors { horizontalCenter: parent.horizontalCenter; top: dndWrap.bottom; topMargin: 12 + (150 - implicitHeight) / 2 }
        visible: root.isEmpty
        spacing: 8

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56

            MaterialShapes.ShapeCanvas {
                anchors.centerIn: parent
                width: Math.max(1, Math.round(56 * root.emptyShape))
                height: width
                rotation: -120 * (1 - root.emptyShape)
                opacity: Math.min(1, root.emptyShape * 4)
                roundedPolygon: MatrialShapeFn.getSunny()
                color: Colors.surfaceContainerHigh
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.dnd ? "notifications_paused" : "done_all"
                iconSize: Math.max(1, Math.round(8 + 14 * root.emptyIcon))
                opacity: Math.min(1, root.emptyIcon * 3)
                customColor: Colors.primary
            }
        }

        CustomText {
            Layout.alignment: Qt.AlignHCenter
            opacity: root.emptyT1
            transform: Translate { y: 10 * (1 - root.emptyT1) }
            content: "You're all caught up"
            size: 13
            weight: 600
        }

        CustomText {
            Layout.alignment: Qt.AlignHCenter
            opacity: root.emptyT2
            transform: Translate { y: 10 * (1 - root.emptyT2) }
            content: root.dnd ? "New ones will wait here quietly" : "New notifications will show up here"
            size: 11
            customColor: Colors.outline
        }
    }

    component SectionLabel: CustomText {
        Layout.leftMargin: 6
        Layout.bottomMargin: 4
        size: 12
        weight: 600
        customColor: Colors.outline
    }

    component GroupRow: Item {
        id: gr

        required property var modelData
        required property int index
        property string section: ""
        property int order: 0
        property bool leaving: false
        property real keep: 1
        property real lift: 0
        property real fade: 1

        readonly property bool opened: groupItem.opened
        readonly property var rep: gr.section === "new" ? freshRep : olderRep
        readonly property var prev: { root.joinTick; return gr.index > 0 ? gr.rep.itemAt(gr.index - 1) : null }
        readonly property var next: { root.joinTick; return gr.rep.itemAt(gr.index + 1) }
        readonly property bool joinUp: !!gr.prev && !gr.leaving && !gr.prev.leaving && (gr.opened || gr.prev.opened)
        readonly property bool joinDown: !!gr.next && !gr.leaving && !gr.next.leaving && (gr.opened || gr.next.opened)
        property real joinUpT: gr.joinUp ? 1 : 0
        property real joinDownT: gr.joinDown ? 1 : 0
        Behavior on joinUpT { NumberAnimation { duration: M3Motion.spatialDuration("default"); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        Behavior on joinDownT { NumberAnimation { duration: M3Motion.spatialDuration("default"); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }

        Layout.fillWidth: true
        Layout.topMargin: Math.round(-5 * gr.joinUpT)
        Layout.preferredHeight: groupItem.implicitHeight * gr.keep
        clip: gr.keep < 0.999

        Component.onCompleted: if (root.ready) enterAnim.start()

        Connections {
            target: root
            function onCollapseRow(group) {
                if (group !== gr.modelData || gr.leaving)
                    return
                gr.leaving = true
                gr.fade = 0
                enterAnim.stop()
                cascadeFx.stop()
                collapseFx.start()
            }
            function onOpenSeqChanged() {
                if (gr.leaving)
                    return
                enterAnim.stop()
                cascadeFx.stop()
                gr.keep = 1
                gr.fade = 0
                gr.lift = 12
                cascadePause.duration = 120 + gr.order * 40
                cascadeFx.start()
            }
            function onClearingChanged() {
                if (!root.clearing || gr.leaving)
                    return
                gr.leaving = true
                sweepPause.duration = Math.max(0, root.shownRows - 1 - gr.order) * 35
                sweepTo.to = gr.width + 40
                sweepFx.start()
            }
        }

        SequentialAnimation {
            id: cascadeFx
            PauseAnimation { id: cascadePause }
            ParallelAnimation {
                NumberAnimation { target: gr; property: "fade"; to: 1; duration: 320; easing.type: Easing.OutCubic }
                NumberAnimation { target: gr; property: "lift"; to: 0; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
            }
        }

        NumberAnimation {
            id: collapseFx
            target: gr
            property: "keep"
            to: 0
            duration: M3Motion.spatialDuration("fast")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: M3Motion.spatialCurve("fast")
            onFinished: ServiceNotification.removeGroup(gr.modelData)
        }

        SequentialAnimation {
            id: sweepFx
            PauseAnimation { id: sweepPause }
            NumberAnimation { id: sweepTo; target: mover; property: "x"; duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.closeCurve }
        }

        ParallelAnimation {
            id: enterAnim
            NumberAnimation { target: gr; property: "keep"; from: 0; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
            NumberAnimation { target: gr; property: "lift"; from: -14; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: M3Motion.panel.openCurve }
            NumberAnimation { target: gr; property: "fade"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
        }

        Item {
            id: mover
            width: gr.width
            height: groupItem.implicitHeight
            opacity: gr.fade
            transform: Translate { y: gr.lift }

            HeroTag { key: "notif:" + (gr.modelData?.appName ?? ""); item: groupItem; target: true }

            NotificationGroupItem {
                id: groupItem
                width: mover.width
                group: gr.modelData
                index: gr.index
                topR: 20 - 14 * gr.joinUpT
                bottomR: 20 - 14 * gr.joinDownT
                listDragIndex: root.dragSection === gr.section ? root.dragIndex : -1
                listDragDistance: root.dragDistance
                dismissThreshold: root.dismissThreshold
                dragSettling: root.dragIndex < 0
                dismissTarget: root.dismissTarget

                onExpandRequested: root.reveal(gr)
                onDragBegan: i => root.beginDrag(gr.section, i)
                onDragMoved: d => root.updateDrag(d)
                onDragCancelled: root.endDrag()
                onDragDismissed: toRight => root.flingAway(gr.section, gr.index, gr.modelData, toRight)
            }
        }
    }
}
