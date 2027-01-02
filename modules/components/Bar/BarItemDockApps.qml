import Quickshell
import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: root.model.length > 0

    readonly property string showMode: BarLayout.opt(root.itemId, "show") ?? "all"
    readonly property bool dimmed: BarLayout.opt(root.itemId, "dim") === true
    readonly property bool windowList: BarLayout.opt(root.itemId, "windowList") !== false
    readonly property bool badgeCount: BarLayout.opt(root.itemId, "notifCount") === true

    readonly property var model: {
        const all = ServiceApps.dockModel
        if (root.showMode === "pinned")   return all.filter(e => !!e.pinned)
        if (root.showMode === "unpinned") return all.filter(e => !e.pinned)
        if (root.showMode === "idle")     return all.filter(e => !!e.pinned && (e.toplevels?.length ?? 0) === 0)
        return all
    }
    readonly property int entriesVersion: ServiceApps.list.length
    readonly property real icon: root.host && root.host.appIconSize ? root.host.appIconSize : 32
    readonly property real across: Math.min(root.icon + 22, root.host && root.host.barH ? root.host.barH : root.icon + 22)
    readonly property real cell: root.icon + 12
    readonly property real stride: root.cell + 2
    readonly property bool editing: !!root.host && !!root.host.editing
    readonly property bool vertical: !!root.host && root.host.vertical === true
    readonly property bool verticalReady: true
    readonly property string side: root.host && root.host.frame ? root.host.frame.side : "bottom"
    readonly property real along: root.gripW + Math.max(0, root.model.length * root.stride - 2)
    property real gripW: root.editing ? 22 : 0

    readonly property var appRects: root.model.map((e, i) => ({
        appId: e.appId ?? "",
        pinned: !!e.pinned,
        x: root.gripW + i * root.stride,
        w: root.cell
    }))

    function genieClick(dockItem) {
        const tls = Array.from(dockItem.modelData.toplevels)
        const shown = tls.filter(t => !ServiceGenie.isMinimized(t))
        const hidden = tls.filter(t => ServiceGenie.isMinimized(t))
        if (shown.length > 0) {
            const focused = shown.find(t => t.activated)
            if (focused && ((SettingsConfig.general ?? {}).genieClickMinimize ?? true)) {
                ServiceGenie.minimize(focused)
                dockItem.landSoon()
            } else
                shown[0].activate()
        } else if (hidden.length > 0) {
            ServiceGenie.restore(hidden[hidden.length - 1])
        } else {
            ServiceGenie.launch(dockItem.modelData.appId, dockItem)
            dockItem.startLaunch()
            dockItem.kick()
        }
    }

    readonly property QtObject editor: root.host && root.host.editor ? root.host.editor : null
    readonly property bool appDrag: !!root.editor && root.editor.mode === "app"
    readonly property int dragFrom: {
        if (!root.appDrag)
            return -1
        const want = root.editor.appId.toLowerCase()
        return root.model.findIndex(e => (e.appId ?? "").toLowerCase() === want)
    }
    readonly property int dropAt: root.appDrag ? root.editor.appDropIndex : -1

    function shiftFor(i) {
        if (root.dropAt < 0 || root.dragFrom < 0 || i === root.dragFrom)
            return 0
        let s = 0
        let j = i
        if (i > root.dragFrom) {
            s -= root.stride
            j = i - 1
        }
        if (j >= root.dropAt)
            s += root.stride
        return s
    }

    implicitWidth: root.vertical ? root.across : root.along
    implicitHeight: root.vertical ? root.along : root.across
    opacity: root.dimmed && !root.editing ? 0.55 : 1
    Behavior on opacity { EffectsAnim { speed: "fast" } }

    Behavior on gripW {
        SpatialAnim { speed: "fast" }
    }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        visible: root.gripW > 1
        x: root.vertical ? (parent.width - width) / 2 : 2
        y: root.vertical ? 2 : (parent.height - height) / 2
        width: root.vertical ? root.cell - 8 : Math.max(0, root.gripW - 6)
        height: root.vertical ? Math.max(0, root.gripW - 6) : root.cell - 8
        radius: Math.min(width, height) / 2
        color: Qt.alpha(Colors.outline, 0.14)
        opacity: Math.min(1, root.gripW / 22)

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "drag_indicator"
            iconSize: 16
            customColor: Colors.surfaceText
        }
    }

    GlideHover {
        id: glide
        enabledGlide: Settings.hoverGlide && !root.editing
        lean: root.host ? (root.host.lean ?? 0) : 0
        leanRadius: root.host ? (root.host.pillRadius ?? -1) : -1
        leanVertical: root.vertical
    }

    Repeater {
        model: root.model

        delegate: Item {
            id: dockItem
            required property var modelData
            required property int index

            readonly property bool isRunning: dockItem.modelData.toplevels.length > 0
            readonly property bool isActive: dockItem.modelData.toplevels.some(t => t.activated)
            readonly property bool allMinimized: Features.genie && dockItem.isRunning
                && dockItem.modelData.toplevels.every(t => ServiceGenie.isMinimized(t))
            readonly property int winCount: Math.min(dockItem.modelData.toplevels.length, 3)
            readonly property bool pinned: !!dockItem.modelData.pinned
            readonly property bool offer: root.editing && !dockItem.pinned
            readonly property string appKey: (dockItem.modelData.appId ?? "").toLowerCase()
            readonly property bool notifLift: GlobalStates.notifLiftApp !== "" && GlobalStates.notifLiftApp === dockItem.appKey
            readonly property int notifCount: GlobalStates.notifBadges[dockItem.appKey] ?? 0
            readonly property real hopDir: root.side === "left" || root.side === "top" ? 1 : -1
            property real pulse: 1
            property real hop: 0
            property int liveCount: dockItem.modelData.toplevels.length

            function kick() {
                if (!ServiceGenie.iconReacts)
                    return
                landAnim.stop()
                kickAnim.restart()
            }

            function startLaunch() {
                if (dockItem.liveCount > 0)
                    return
                dockItem.launching = true
                launchTimeout.restart()
            }

            function landSoon() {
                if (ServiceGenie.iconReacts && !ServiceGenie.inPlace)
                    landTimer.restart()
            }

            onLiveCountChanged: {
                if (dockItem.liveCount > 0)
                    dockItem.launching = false
                if (dockItem.liveCount < dockItem.seenCount && Features.genie)
                    dockItem.landSoon()
                dockItem.seenCount = dockItem.liveCount
            }
            property int seenCount: 0
            property bool launching: false
            property real launchPulse: 0

            Timer {
                id: launchTimeout
                interval: 10000
                onTriggered: dockItem.launching = false
            }

            SequentialAnimation {
                running: dockItem.launching
                loops: Animation.Infinite
                onStopped: dockItem.launchPulse = 0
                NumberAnimation { target: dockItem; property: "launchPulse"; from: 0; to: 1; duration: 550; easing.type: Easing.InOutSine }
                NumberAnimation { target: dockItem; property: "launchPulse"; from: 1; to: 0; duration: 550; easing.type: Easing.InOutSine }
            }

            Timer {
                id: landTimer
                interval: Features.genie ? Math.max(60, ServiceGenie.closeMs * 0.9) : 300
                onTriggered: {
                    kickAnim.stop()
                    dockItem.hop = 0
                    landAnim.restart()
                }
            }

            SequentialAnimation {
                id: landAnim
                NumberAnimation { target: dockItem; property: "pulse"; to: 1.2; duration: 90; easing.type: Easing.OutCubic }
                NumberAnimation { target: dockItem; property: "pulse"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
            }

            ParallelAnimation {
                id: kickAnim
                SequentialAnimation {
                    NumberAnimation { target: dockItem; property: "pulse"; to: 0.82; duration: 85; easing.type: Easing.OutCubic }
                    NumberAnimation { target: dockItem; property: "pulse"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 80 }
                    NumberAnimation { target: dockItem; property: "hop"; to: 8; duration: 150; easing.type: Easing.OutCubic }
                    NumberAnimation { target: dockItem; property: "hop"; to: 0; duration: 190; easing.type: Easing.InCubic }
                }
            }

            Component.onCompleted: {
                dockItem.seenCount = dockItem.liveCount
                GlobalStates.registerDockIcon(dockItem.modelData.appId, dockItem)
            }
            Component.onDestruction: {
                GlobalStates.unregisterDockIcon(dockItem.modelData.appId, dockItem)
                glide.hover(plate, false)
            }

            readonly property real pos: root.gripW + dockItem.index * root.stride
            readonly property real lift: dockItem.notifLift ? (root.side === "left" || root.side === "top" ? 10 : -10) : 0
            x: root.vertical ? 0 : dockItem.pos
            y: root.vertical ? dockItem.pos : 0
            width: root.vertical ? root.width : root.cell
            height: root.vertical ? root.cell : root.height
            opacity: root.appDrag && dockItem.index === root.dragFrom ? 0 : 1

            transform: Translate {
                x: root.vertical ? dockItem.lift : root.shiftFor(dockItem.index)
                y: root.vertical ? root.shiftFor(dockItem.index) : dockItem.lift
                Behavior on x {
                    SpatialAnim { speed: "fast" }
                }
                Behavior on y {
                    SpatialAnim { speed: "default" }
                }
            }

            Rectangle {
                id: plate
                anchors.centerIn: parent
                width: root.icon + 8
                height: width
                radius: root.host && root.host.isPill ? Math.max(0, root.host.pillRadius - (root.host.barH - width) / 2) : 10
                antialiasing: true
                transform: Matrix4x4 {
                    readonly property real s: root.host ? (root.host.lean ?? 0) : 0
                    matrix: s === 0 ? Qt.matrix4x4()
                        : root.vertical ? Qt.matrix4x4(1, 0, 0, 0, -s, 1, 0, s * plate.width / 2, 0, 0, 1, 0, 0, 0, 0, 1)
                        : Qt.matrix4x4(1, -s, 0, s * plate.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                color: dockItem.isActive ? Colors.primaryContainer : Qt.alpha(Colors.primaryContainer, 0)
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    radius: parent.radius
                    color: Colors.surfaceText
                    opacity: dockIconArea.containsMouse && !glide.enabledGlide ? (dockIconArea.pressed ? 0.14 : 0.08) : 0
                    Behavior on opacity { EffectsAnim { speed: "fast" } }
                }
            }

            HeroTag {
                key: !!root.host && root.host.dockAppId === (dockItem.modelData.appId ?? "")
                     && ["dockPreview", "dockMenu"].indexOf(root.host.panelKind !== "" ? root.host.panelKind : root.host.heroKind) >= 0
                     ? "dockIcon" : "-"
                item: dockIconImg
                owner: root
            }

            Image {
                id: dockIconImg
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.vertical ? dockItem.hop * dockItem.hopDir : 0
                anchors.verticalCenterOffset: root.vertical ? 0 : dockItem.hop * dockItem.hopDir
                width: root.icon * dockItem.pulse
                height: width
                source: root.entriesVersion >= 0
                    ? IconUtil.themeIcon(DesktopEntries.heuristicLookup(dockItem.modelData.appId)?.icon, "image-missing")
                    : ""
                sourceSize.width: 96
                sourceSize.height: 96
                smooth: true
                mipmap: true
                fillMode: Image.PreserveAspectFit
                opacity: dockItem.offer ? 0.5 : 1
                Behavior on opacity { EffectsAnim { speed: "fast" } }

            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                visible: dockItem.offer
                x: parent.width / 2 + root.icon / 2 - width + 4
                y: parent.height / 2 - root.icon / 2 - 4
                width: 18
                height: 18
                radius: 9
                color: Colors.primary

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: "push_pin"
                    iconSize: 12
                    customColor: Colors.primaryText
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                visible: dockItem.notifCount > 0 && !dockItem.offer && !root.badgeCount
                x: parent.width / 2 + root.icon / 2 - width + 2
                y: parent.height / 2 - root.icon / 2 - 2
                width: 8
                height: 8
                radius: 4
                color: Colors.error
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                visible: dockItem.notifCount > 0 && !dockItem.offer && root.badgeCount
                x: parent.width / 2 + root.icon / 2 - width + 6
                y: parent.height / 2 - root.icon / 2 - 6
                width: Math.max(18, badgeText.implicitWidth + 8)
                height: 18
                radius: 9
                color: Colors.error

                CustomText {
                    id: badgeText
                    anchors.centerIn: parent
                    content: dockItem.notifCount
                    size: 11
                    weight: 700
                    customColor: Colors.errorText
                }
            }

            Rectangle {
                readonly property real len: dockItem.launching ? 6 + 8 * dockItem.launchPulse
                    : dockItem.winCount === 1 ? 6 : dockItem.winCount === 2 ? 12 : 18
                readonly property bool hollow: dockItem.allMinimized && !dockItem.isActive && !dockItem.launching
                visible: dockItem.isRunning || dockItem.launching
                x: !root.vertical ? (parent.width - width) / 2 : root.side === "left" ? 3 : parent.width - width - 3
                y: root.vertical ? (parent.height - height) / 2
                    : root.side === "top" ? 3 : parent.height - height - 3
                width: root.vertical ? 4 : len
                height: root.vertical ? len : 4
                radius: 2
                opacity: dockItem.launching ? 0.35 + 0.65 * dockItem.launchPulse : 1
                color: dockItem.isActive || dockItem.launching ? Colors.primary
                    : hollow ? Qt.alpha(Colors.outline, 0) : Colors.outline
                border.width: hollow ? 1.5 : 0
                border.color: Colors.outline

                Behavior on width { enabled: !dockItem.launching; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: !dockItem.launching; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            MouseArea {
                id: dockIconArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onEntered: if (root.windowList && root.host && root.host.appEntered) root.host.appEntered(dockItem.modelData, dockItem)
                onExited: if (root.host && root.host.appExited) root.host.appExited()
                onContainsMouseChanged: glide.hover(plate, dockIconArea.containsMouse)

                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        if (Features.genie)
                            root.genieClick(dockItem)
                        else if (dockItem.modelData.toplevels.length > 0)
                            dockItem.modelData.toplevels[0].activate()
                        else if (ServiceApps.launch(dockItem.modelData.appId))
                            dockItem.startLaunch()
                    } else if (root.host && root.host.appMenu) {
                        root.host.appMenu(dockItem.modelData, dockItem)
                    }
                }
            }
        }
    }
}
