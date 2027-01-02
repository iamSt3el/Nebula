import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool shown: true
    readonly property bool vertical: !!root.host && root.host.vertical === true
        && (!root.host.compactFor || root.host.compactFor(root.itemId))
    readonly property bool verticalReady: root.vertical
    readonly property bool flexible: !root.vertical
    readonly property bool tint: BarLayout.opt(root.itemId, "tint") === true
    readonly property real roundT: root.host && root.host.roundT !== undefined ? root.host.roundT : 0
    readonly property real fixedPart: root.tint ? 36 : 40
    readonly property bool appIcon: BarLayout.opt(root.itemId, "icon") !== "generic"
    readonly property string appId: ServiceApps.toplevelAppId(ToplevelManager.activeToplevel)
    readonly property string iconSrc: root.appIcon && root.appId !== "" && ServiceApps.list.length >= 0
        ? IconUtil.themeIcon(DesktopEntries.heuristicLookup(root.appId)?.icon ?? "", true) : ""
    readonly property color ink: root.tint ? Colors.secondaryContainerText : Colors.surfaceText
    readonly property color subInk: root.tint ? Qt.alpha(Colors.secondaryContainerText, 0.75) : Colors.outline

    readonly property real setWidth: BarLayout.opt(root.itemId, "width") ?? 160
    readonly property bool fixed: root.setWidth > 0
    readonly property real target: root.fixed ? root.setWidth : 200
    readonly property real cap: root.host && root.host.maxWidth > 0
        ? Math.max(0, Math.min(root.target, root.host.maxWidth - root.host.fixedWidth - root.fixedPart))
        : root.target

    readonly property bool titled: root.cap > 4 && !root.vertical
    readonly property real squeezed: {
        if (root.vertical || root.cap >= root.target)
            return 0
        const app = BarLayout.opt(root.itemId, "lines") !== "one" ? winAppText.implicitWidth : 0
        const want = root.fixed ? root.target : Math.min(root.target, Math.max(app, winTitleText.implicitWidth))
        return Math.max(0, want - (root.titled ? titleBox.width : 0))
    }

    implicitWidth: root.vertical ? 32 : root.fixedPart + (root.titled ? titleBox.width : 0) + (root.tint ? 12 : 0)
    implicitHeight: 32

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        visible: root.tint
        radius: height / 2
        color: Colors.secondaryContainer
    }

    HeroTag { key: "app"; item: appPlate; owner: root }
    HeroTag { key: "winTitle"; item: winTitleText; owner: root }
    HeroTag { key: "winApp"; item: winAppText; owner: root }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        id: appPlate
        x: root.vertical ? (parent.width - width) / 2 : root.tint ? 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: root.tint ? 24 : 32
        height: width
        radius: root.tint ? 12 : 10 + (width / 2 - 10) * root.roundT
        color: root.tint ? Colors.surfaceContainerLowest : Colors.surfaceContainer

        IconImage {
            anchors.centerIn: parent
            visible: root.iconSrc !== ""
            implicitSize: root.tint ? 16 : 20
            source: root.iconSrc
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            visible: root.iconSrc === ""
            content: Hyprland.activeToplevel ? "web_asset" : "desktop_windows"
            iconSize: root.tint ? 15 : 18
            customColor: root.ink
        }
    }

    Item {
        id: titleBox
        x: root.fixedPart
        anchors.verticalCenter: parent.verticalCenter
        visible: root.titled
        width: root.fixed ? root.cap : titleCol.implicitWidth
        height: titleCol.implicitHeight

        ColumnLayout {
            id: titleCol
            width: implicitWidth
            spacing: 0

            CustomText {
                id: winAppText
                visible: BarLayout.opt(root.itemId, "lines") !== "one"
                Layout.maximumWidth: root.cap
                content: ToplevelManager.activeToplevel
                         ? ServiceApps.appLabel(root.appId)
                         : "Desktop"
                size: 10
                weight: 700
                customColor: root.subInk
                elide: Text.ElideRight
            }
            CustomText {
                id: winTitleText
                Layout.maximumWidth: root.cap
                content: ToplevelManager.activeToplevel
                         ? (ToplevelManager.activeToplevel.title ?? "")
                         : "Workspace " + (Hyprland.focusedMonitor?.activeWorkspace?.id ?? "")
                size: 12
                weight: 800
                customColor: root.ink
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.host) root.host.openPanel("windowInfo", root)
    }
}
