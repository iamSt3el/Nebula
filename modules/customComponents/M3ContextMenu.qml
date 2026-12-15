import QtQuick
import QtQuick.Effects
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property alias title: menuBody.title
    property alias subtitle: menuBody.subtitle
    property alias subtitleElide: menuBody.subtitleElide
    property alias iconSource: menuBody.iconSource
    property alias thumbSource: menuBody.thumbSource
    property alias glyph: menuBody.glyph
    property alias actions: menuBody.actions
    property real menuWidth: 230
    property real margin: 4

    property bool shown: false
    property real originX: 0
    property real originY: 0
    readonly property bool active: root.shown || !menuAlpha.settled || menuAlpha.value > 0.002

    signal closed

    function open(x, y) {
        root.originX = x
        root.originY = y
        root.shown = true
    }

    function close() {
        if (!root.shown)
            return
        root.shown = false
        root.closed()
    }

    visible: root.active
    z: 50

    M3Spring {
        id: menuGrow
        to: root.shown ? 1 : 0.8
        speed: "fast"
    }

    M3Spring {
        id: menuAlpha
        to: root.shown ? 1 : 0
        speed: "fastEffects"
    }

    MouseArea {
        anchors.fill: parent
        visible: root.shown
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: root.close()
        onWheel: wheel => wheel.accepted = true
    }

    Item {
        id: menuFrame
        width: root.menuWidth
        height: menuBody.implicitHeight
        x: Math.max(root.margin, Math.min(root.originX, root.width - root.menuWidth - root.margin))
        y: root.originY + menuFrame.height > root.height - root.margin
            ? Math.max(root.margin, root.originY - menuFrame.height)
            : root.originY
        enabled: root.shown
        opacity: Math.max(0, Math.min(1, menuAlpha.value))
        transform: Scale {
            origin.x: Math.max(0, Math.min(menuFrame.width, root.originX - menuFrame.x))
            origin.y: Math.max(0, Math.min(menuFrame.height, root.originY - menuFrame.y))
            xScale: menuGrow.value
            yScale: menuGrow.value
        }

        RectangularShadow {
            anchors.fill: menuCard
            radius: menuCard.radius
            blur: 18
            offset.y: 4
            color: Qt.alpha(Colors.shadow ?? "#000000", 0.35)
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: menuCard
            anchors.fill: parent
            radius: 18
            color: Colors.surfaceContainer
        }

        MenuBody {
            id: menuBody
            anchors.fill: parent
            onClose: root.close()
        }
    }
}
