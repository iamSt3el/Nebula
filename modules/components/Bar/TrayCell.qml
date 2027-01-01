import QtQuick
import qs.modules.customComponents
import qs.modules.settings
import qs.modules.utils

Rectangle {
    id: cell

    property var tray: null
    property real iconPx: 18
    property real plate: 30
    property real iconGrow: 1
    property bool tips: false
    property Item glide: null
    property Item heroOwner: null
    property string lastIcon: ""
    readonly property string icon: cell.tray ? cell.tray.icon : cell.lastIcon

    signal menuRequested(var trayItem, Item source)
    signal activated

    onIconChanged: if (cell.tray) cell.lastIcon = cell.icon

    implicitWidth: cell.plate
    implicitHeight: cell.plate
    radius: cell.plate / 2
    color: iconArea.containsMouse && !(cell.glide && cell.glide.enabledGlide) ? Colors.primaryContainer : Qt.alpha(Colors.primaryContainer, 0)
    Component.onDestruction: if (cell.glide) cell.glide.hover(cell, false)
    Behavior on color { ColorAnimation { duration: 150 } }

    HeroTag {
        key: cell.tray && cell.heroOwner && cell.heroOwner.host && cell.heroOwner.host.trayMenuItem === cell.tray ? "trayIcon" : "-"
        item: trayIconImg
        owner: cell.heroOwner
    }
    CustomIconImage {
        id: trayIconImg
        anchors.centerIn: parent
        anchors.alignWhenCentered: cell.iconGrow === 1
        isColor: false
        source: cell.icon
        size: cell.iconPx
        width: cell.iconPx * cell.iconGrow
        height: width
        Component.onCompleted: trayIconImg.backer.sourceSize = Qt.binding(() => Qt.size(cell.iconPx, cell.iconPx))
    }

    CustomToolTip {
        content: cell.tray ? cell.tray.tooltipTitle || cell.tray.title || cell.tray.id || "" : ""
        visible: cell.tips && iconArea.containsMouse && content !== ""
    }

    MouseArea {
        id: iconArea
        anchors.fill: parent
        enabled: !!cell.tray
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.RightButton | Qt.LeftButton | Qt.MiddleButton
        onContainsMouseChanged: if (cell.glide) cell.glide.hover(cell, iconArea.containsMouse)

        onClicked: event => {
            const it = cell.tray
            if (!it)
                return
            if (event.button === Qt.RightButton) {
                if (it.hasMenu)
                    cell.menuRequested(it, cell)
                else
                    it.secondaryActivate()
            } else if (event.button === Qt.MiddleButton) {
                it.secondaryActivate()
            } else if (it.onlyMenu && it.hasMenu) {
                cell.menuRequested(it, cell)
            } else {
                it.activate()
                cell.activated()
            }
        }
    }
}
