pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property var closer: null
    property real room: 900
    property real fixedH: -1
    property string page: "home"
    property bool far: false
    property bool vertical: false
    property bool sideFar: false
    property bool tabMoving: false
    property real tabShift: 0
    property real tabDepth: 0
    property real topLeftRadius: 28
    property real topRightRadius: 28
    property real bottomLeftRadius: 28
    property real bottomRightRadius: 28
    property bool tracking: false
    readonly property real topShift: root.vertical && root.tracking ? root.tabShift : 0

    readonly property DashActions actions: DashActions { closer: root.closer }
    readonly property bool passwordPrompt: root.inPage && sub.pageItem ? (sub.pageItem.passwordPrompt ?? false) : false

    readonly property real availH: root.fixedH > 0 ? Math.min(root.fixedH, root.room) : root.room
    readonly property real homeH: content.item ? content.item.implicitHeight : 600

    readonly property bool inPage: root.page !== "home"
    readonly property real pageW: 380
    readonly property real pageH: 600
    property real homeW: 0
    property real homeHt: 0
    property real subW: 0
    property real subH: 0
    property string livePage: ""

    implicitWidth: root.inPage ? root.pageW : 460
    implicitHeight: root.inPage ? root.pageH : root.homeH
    readonly property real maxContentH: root.fixedH > 0 ? root.room : root.implicitHeight

    function alongX(w) {
        return root.vertical ? (root.sideFar ? root.width - w : 0) : Math.round((root.width - w) / 2)
    }

    function settle() {
        if (root.width <= 0)
            return
        if (root.inPage) {
            root.subW = root.width
            root.subH = root.height
            return
        }
        root.homeW = root.width
        root.homeHt = root.height
    }

    onWidthChanged: Qt.callLater(root.settle)
    onHeightChanged: Qt.callLater(root.settle)
    onAvailHChanged: Qt.callLater(root.settle)
    onPageChanged: {
        if (root.page !== "home") {
            if (root.livePage !== root.page) {
                sub.reset()
                root.livePage = root.page
            }
            sub.open()
        } else {
            sub.close()
        }
        root.tracking = true
        Qt.callLater(root.settle)
        Qt.callLater(root.endTrack)
    }
    onTabMovingChanged: root.endTrack()

    function endTrack() {
        if (!sub.busy && !root.tabMoving)
            root.tracking = false
    }

    Component.onCompleted: {
        ServiceDashData.retainSystem()
        root.settle()
        root.remember()
    }
    onImplicitHeightChanged: root.remember()

    function remember() {
        if (root.page === "home" && content.item)
            GlobalStates.dashboardHeight = root.implicitHeight
    }
    Component.onDestruction: {
        ServiceDashData.releaseSystem()
    }

    Item {
        id: home
        x: root.alongX(width)
        y: root.far ? root.height - height : root.topShift
        width: root.inPage && root.homeW > 0 ? root.homeW : root.width
        height: root.inPage && root.homeHt > 0 ? root.homeHt : root.height
        opacity: sub.homeInk
        visible: opacity > 0.01 || sub.busy
        enabled: !root.inPage

        Loader {
            id: content
            anchors.fill: parent
            sourceComponent: ServiceDashScene.on ? windowComp : sidebarComp
        }
    }

    PanelPageMorph {
        id: sub
        anchors.fill: parent
        far: root.far
        origin: content.item && content.item.tileRev >= 0 ? content.item.tileOf(root.livePage) : null
        pageBox: {
            const w = root.inPage || root.subW <= 0 ? root.width : root.subW
            const h = root.inPage || root.subH <= 0 ? root.height : root.subH
            return Qt.rect(root.alongX(w), root.far ? root.height - (root.tracking && root.tabDepth > 0 ? root.tabDepth : h) : root.topShift, w, h)
        }
        onBusyChanged: root.endTrack()
        page: root.livePage === "wifi" ? wifiComp : root.livePage === "bluetooth" ? btComp
            : root.livePage === "reading" ? readingComp : null
    }

    Component {
        id: sidebarComp
        DashSidebar {
            actions: root.actions
            onOpened: key => root.page = key
        }
    }

    Component {
        id: windowComp
        DashWindow {
            actions: root.actions
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
            onOpened: key => root.page = key
        }
    }

    Component {
        id: wifiComp
        Wifi {
            showBack: true
            onBackClicked: root.page = "home"
        }
    }

    Component {
        id: btComp
        Bluetooth {
            showBack: true
            onBackClicked: root.page = "home"
        }
    }

    Component {
        id: readingComp
        DashReading {
            onBackClicked: root.page = "home"
        }
    }
}
