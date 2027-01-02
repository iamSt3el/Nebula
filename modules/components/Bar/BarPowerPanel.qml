pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 36

    property bool firmwareAsk: false
    signal closeRequested()

    function run(action) {
        if (action === "lock")     { root.closeRequested(); lockDelay.restart(); return }
        if (action === "sleep")    { Quickshell.execDetached(["systemctl", "suspend"]);     return }
        if (action === "logout" || action === "restart" || action === "shutdown" || action === "firmware") {
            ServiceFarewell.run(action)
            root.closeRequested()
        }
    }

    readonly property bool slides: Settings.powerPanelStyle === "slide"
    readonly property var openApps: ServiceApps.dockModel.filter(a => a.toplevels.length > 0).map(a => {
        const entry = ServiceApps.entryFor(a.appId)
        const name = entry?.name ?? ServiceApps.appLabel(a.appId)
        return {
            name: name,
            icon: IconUtil.themeIcon(entry?.icon, "image-missing"),
            note: a.toplevels.length > 1 ? a.toplevels.length + " windows" : root.noteOf(a.toplevels[0].title ?? "", name)
        }
    })

    function noteOf(title, name) {
        const cut = title.replace(/\s+[—–-]\s+[^—–-]*$/, tail => tail.toLowerCase().indexOf(name.split(" ")[0].toLowerCase()) >= 0 ? "" : tail)
        return cut.toLowerCase() === name.toLowerCase() ? "" : cut
    }

    function resetAll() {
        body.item?.back()
        root.firmwareAsk = false
    }

    onVisibleChanged: {
        GlobalStates.powerPanelOpen = root.visible
        if (root.visible) {
            ServiceSystemInfo.getUptime()
            return
        }
        body.item?.clear()
        root.firmwareAsk = false
    }
    Component.onCompleted: {
        GlobalStates.powerPanelOpen = root.visible
        ServiceSystemInfo.getUptime()
    }
    Component.onDestruction: GlobalStates.powerPanelOpen = false

    Timer {
        id: lockDelay
        interval: 250
        onTriggered: GlobalStates.lockRequested()
    }

    Timer {
        id: firmwareTimer
        interval: 3000
        onTriggered: root.firmwareAsk = false
    }

    Item {
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.isAutoRepeat)
                return
            if (event.key === Qt.Key_Escape) {
                if (body.item?.busy || root.firmwareAsk) {
                    root.resetAll()
                } else {
                    root.closeRequested()
                }
                event.accepted = true
                return
            }
            switch (event.key) {
            case Qt.Key_L: body.item?.press("lock");     event.accepted = true; break
            case Qt.Key_S: body.item?.press("sleep");    event.accepted = true; break
            case Qt.Key_E: body.item?.press("logout");   event.accepted = true; break
            case Qt.Key_R: body.item?.press("restart");  event.accepted = true; break
            case Qt.Key_P: body.item?.press("shutdown"); event.accepted = true; break
            case Qt.Key_Return:
            case Qt.Key_Enter: body.item?.confirm();     event.accepted = true; break
            }
        }
    }

    ColumnLayout {
        id: col
        x: 18
        y: 18
        width: root.width - 36
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            CustomText {
                Layout.fillWidth: true
                content: "Power"
                size: 20
                weight: 600
            }
            CustomText {
                visible: (ServiceSystemInfo.uptime ?? "") !== ""
                content: "Up " + (ServiceSystemInfo.uptime ?? "")
                size: 13
                weight: 400
                customColor: Colors.surfaceVariantText
            }
        }

        Loader {
            id: body
            Layout.fillWidth: true
            sourceComponent: root.slides ? slidesComp : takeoverComp
        }

        HeroTag { key: "power"; item: body.item?.heroItem ?? null; target: true }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: root.slides ? 4 : 0
            implicitHeight: 44
            radius: 22
            color: root.firmwareAsk ? Colors.errorContainer
                 : fwMa.containsMouse ? Colors.surfaceContainerHigh : Colors.surfaceContainer
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            Row {
                anchors.centerIn: parent
                spacing: 8

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "developer_board"
                    iconSize: 18
                    customColor: root.firmwareAsk ? Colors.errorContainerText : Colors.surfaceVariantText
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: root.firmwareAsk ? "Click again to restart to firmware" : "Restart to firmware"
                    size: 13
                    weight: 500
                    customColor: root.firmwareAsk ? Colors.errorContainerText : Colors.surfaceVariantText
                }
            }

            MouseArea {
                id: fwMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.firmwareAsk) {
                        root.firmwareAsk = false
                        root.run("firmware")
                        return
                    }
                    root.firmwareAsk = true
                    firmwareTimer.restart()
                }
            }
        }
    }

    Component {
        id: takeoverComp
        PowerTakeover {
            apps: root.openApps
            onPicked: action => root.run(action)
        }
    }

    Component {
        id: slidesComp
        PowerSlides { onPicked: action => root.run(action) }
    }
}
