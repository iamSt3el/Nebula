pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.modules.settings
import qs.modules.services
import qs.modules.utils

Scope {
    id: root

    property bool screenLocked: false
    readonly property bool wordsReady: LockCatalog.normalize(SettingsConfig.lockscreen?.layout) === "words" && ServiceLockWords.scene !== null
    property bool startAnimation: false
    property bool capturing: false
    property var deskShots: ({})
    property url barShot: ""
    property bool barPending: false
    property int inFlight: 0
    property var _held: []
    onScreenLockedChanged: GlobalStates.sessionLocked = root.screenLocked

    function adopt(result) {
        const url = result.url
        root._held = root._held.concat([url])
        result.destroy()
        return url
    }

    function dropShots() {
        root.deskShots = ({})
        root.barShot = ""
        root._held = []
    }

    function requestLock() {
        if (root.screenLocked || root.capturing)
            return
        root.dropShots()
        Hyprland.refreshToplevels()
        root.capturing = true
        root.grabBar()
        deskGuard.restart()
    }

    function grabBar() {
        const bar = ServiceGaps.barItem
        root.barPending = !!bar && bar.visible && bar.width > 0 && bar.grabToImage(result => {
            if (root.capturing || root.screenLocked)
                root.barShot = root.adopt(result)
            else
                result.destroy()
            root.barPending = false
            root.tryEngage()
        })
    }

    function tryEngage() {
        if (!root.barPending && Object.keys(root.deskShots).length >= Quickshell.screens.length)
            root.engage()
    }

    function deskTaken(name, result) {
        if (!root.capturing) {
            result.destroy()
            return
        }
        const shots = Object.assign({}, root.deskShots)
        shots[name] = root.adopt(result)
        root.deskShots = shots
        root.tryEngage()
    }

    function engage() {
        if (!root.capturing)
            return
        deskGuard.stop()
        root.barPending = false
        root.startAnimation = false
        root.screenLocked = true
        root.capturing = false
    }

    function isPrimary(screen) {
        const pm = SettingsConfig.general.primaryMonitor ?? ""
        if (pm !== "" && Quickshell.screens.some(s => s.name === pm))
            return !!screen && screen.name === pm
        return screen === Quickshell.screens[0]
    }

    function deskUrl(name) {
        return root.deskShots[name] ?? ""
    }

    Timer {
        id: deskGuard
        interval: 500
        onTriggered: root.engage()
    }

    Timer {
        id: grabGrace
        interval: 2500
        onTriggered: root.inFlight = 0
    }

    Variants {
        model: root._held

        Image {
            required property url modelData
            source: modelData
            asynchronous: false
            visible: false
        }
    }

    Variants {
        model: root.capturing || root.inFlight > 0 ? Quickshell.screens : []

        PanelWindow {
            id: grabWin
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:lockWindowPusher"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            ScreencopyView {
                id: grabView
                anchors.fill: parent
                captureSource: grabWin.modelData
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent) grabTimer.start()
            }

            Timer {
                id: grabTimer
                interval: 16
                onTriggered: {
                    if (!root.capturing)
                        return
                    const size = grabView.sourceSize.width > 0 ? grabView.sourceSize : Qt.size(grabView.width, grabView.height)
                    const name = grabWin.modelData.name
                    const asked = grabView.grabToImage(result => {
                        root.deskTaken(name, result)
                        root.inFlight = Math.max(0, root.inFlight - 1)
                    }, size)
                    if (asked) {
                        root.inFlight += 1
                        grabGrace.restart()
                    }
                }
            }
        }
    }

    LockContext {
        id: lockContext
        active: root.screenLocked

        onUnlocked: {
            timer.start()
            root.startAnimation = true
        }
    }

    Timer {
        id: timer
        interval: 1000
        onTriggered: {
            root.screenLocked = false
            root.startAnimation = false
            root.inFlight = 0
            root.dropShots()
        }
    }

    WlSessionLock {
        id: lock
        locked: root.screenLocked

        WlSessionLockSurface {
            id: lockSurface
            readonly property string wallUrl: KindleMode.wallpaper === "blank" ? "" : WallpaperTheme.wallpaperScreen || WallpaperTheme.wallpaper
            readonly property var wall: root.screenLocked && root.deskUrl(lockSurface.screen?.name) === "" ? wallPlace.wall() : null
            color: Colors.surface

            LockHandoff {
                id: wallPlace
                shellScreen: lockSurface.screen
            }

            Image {
                x: lockSurface.wall?.x ?? 0
                width: lockSurface.wall?.width ?? parent.width
                height: parent.height
                source: lockSurface.wall ? lockSurface.wallUrl : ""
                fillMode: lockSurface.wall?.fillMode ?? Image.PreserveAspectCrop
                asynchronous: false
                cache: true
                visible: lockSurface.wall !== null
            }

            Image {
                anchors.fill: parent
                source: root.deskUrl(lockSurface.screen.name)
                asynchronous: false
                cache: false
                visible: status === Image.Ready
            }

            Loader {
                id: contentLoader
                active: root.screenLocked
                asynchronous: true
                anchors.fill: parent

                sourceComponent: Item {
                    anchors.fill: parent

                    LockSurface {
                        width: parent.width
                        height: parent.height
                        context: lockContext
                        exiting: root.startAnimation
                        desk: root.deskUrl(lockSurface.screen.name)
                        bar: root.isPrimary(lockSurface.screen) ? root.barShot : ""
                        primary: root.isPrimary(lockSurface.screen)
                        shellScreen: lockSurface.screen
                    }
                }
            }
        }
    }

    Connections {
        target: GlobalStates
        function onLockRequested() { root.requestLock() }
    }

    GlobalShortcut {
        name: "lock"
        description: "Lock the screen"

        onPressed: root.requestLock()
    }
}
