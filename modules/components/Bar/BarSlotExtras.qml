import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: extras

    required property Item cell
    required property Item block
    property bool live: false
    readonly property bool opener: extras.live && extras.cell.isOpener
    readonly property bool leaving: closeBadge.opacity > 0.01

    onLeavingChanged: if (!extras.leaving) Qt.callLater(extras.cell.syncExtras)
    Component.onCompleted: extras.live = true

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        visible: extras.cell.ghost && extras.cell.anchorPin && extras.cell.revealT > 0.001
        opacity: extras.cell.revealT
        x: extras.cell.margin[0] + extras.cell.inset + 14 - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 26 * extras.cell.growU
        height: width
        radius: width / 2
        color: extras.cell.selected ? Colors.primary : Colors.primaryContainer
    }

    MaterialIconSymbol {
        id: ghostIcon
        visible: extras.cell.ghost && extras.cell.revealT > 0.001
        opacity: (extras.cell.anchorPin ? 1 : 0.6) * extras.cell.revealT * extras.cell.contentT
        x: extras.cell.margin[0] + extras.cell.inset + (28 - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        transform: extras.block.vertical ? [ghostFlip] : []

        Matrix4x4 { id: ghostFlip; matrix: extras.block.flipAbout(ghostIcon.width, ghostIcon.height) }
        content: extras.cell.entry ? extras.cell.entry.icon : ""
        iconSize: (extras.cell.anchorPin ? 16 : 18) * extras.cell.iconGrow
        fill: extras.cell.anchorPin ? 1 : 0
        customColor: !extras.cell.anchorPin ? Colors.outline
            : extras.cell.selected ? Colors.primaryText : Colors.primaryContainerText
    }

    Rectangle {
        id: closeBadge
        x: extras.cell.margin[0] + extras.cell.inset + (extras.cell.innerWidth - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: extras.opener ? 28 : 12
        height: width
        radius: width / 2
        color: closeArea.containsMouse ? Colors.primary : Colors.primaryContainer
        opacity: extras.opener ? 1 : 0
        visible: closeBadge.opacity > 0.01
        Behavior on opacity {
            EffectsAnim { speed: "fast" }
        }
        Behavior on width {
            SpatialAnim { speed: "fast" }
        }
        Behavior on color {
            EffectsColorAnim { speed: "fast" }
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "close"
            iconSize: extras.opener ? 16 : 7
            Behavior on iconSize { SpatialAnim { speed: "fast" } }
            customColor: closeArea.containsMouse ? Colors.primaryText : Colors.primaryContainerText
        }

        MouseArea {
            id: closeArea
            anchors.fill: parent
            enabled: extras.opener
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: extras.block.closePanel()
        }

        CustomToolTip { content: "Close"; visible: closeArea.containsMouse }
    }

    Rectangle {
        id: selRing
        visible: extras.live && extras.cell.selected
        x: extras.cell.margin[0] + extras.cell.inset - 3
        anchors.verticalCenter: parent.verticalCenter
        width: extras.cell.innerWidth + 6
        height: Math.max(32, extras.cell.chipHeight + 6)
        radius: 10
        color: "transparent"
        border.width: 2
        border.color: Colors.primary
        property real settle: 1
        scale: 1 + 0.22 * (1 - selRing.settle)
        onVisibleChanged: if (selRing.visible) ringSettle.restart()

        NumberAnimation {
            id: ringSettle
            target: selRing
            property: "settle"
            from: 0
            to: 1
            duration: 340
            easing.type: Easing.OutBack
            easing.overshoot: 1.4
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: selRing.radius + 4
            color: "transparent"
            border.width: 3
            border.color: Qt.alpha(Colors.primary, 0.22)
        }
    }
}
