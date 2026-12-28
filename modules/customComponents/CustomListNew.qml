import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings

Item {
    id: root
    property bool isListClicked: false
    property var currentVal: null
    property var objectVal: null
    property var list: []
    property color color: Colors.surfaceContainerHigh
    property bool expandsInline: false
    property real fieldHeight: 30
    z: isListClicked ? 1000 : 0
    signal listClicked
    signal listChildClicked(var child)

    readonly property real fh: root.expandsInline ? root.fieldHeight : root.height
    readonly property real itemH: 34
    readonly property real gap: 2
    readonly property int count: (root.list ?? []).length
    readonly property real wantH: Math.max(0, Math.min(root.count * (root.itemH + root.gap) - root.gap, 284))
    readonly property real fullH: root.expandsInline ? root.wantH : Math.min(root.wantH, root.room)
    readonly property real edgePad: 14
    property real room: 284
    property bool placed: false
    property bool up: false
    readonly property real bottomR: root.fh / 2

    implicitHeight: root.expandsInline ? root.fieldHeight + (root.reveal > 0 ? root.gap + root.fullH * root.reveal : 0) : 30

    property var _picked: null
    readonly property string shownName: root._picked ?? root.currentVal ?? root.objectVal?.name ?? ""
    onCurrentValChanged: root._picked = null
    onObjectValChanged: root._picked = null

    Timer {
        id: pickedTimer
        interval: 1500
        onTriggered: root._picked = null
    }
    readonly property int selectedIndex: {
        const l = root.list ?? []
        for (let i = 0; i < l.length; i++)
            if (l[i]?.name === root.shownName)
                return i
        return -1
    }

    function fitRoom() {
        const win = root.QsWindow.window
        const tall = win?.screen?.height ?? 0
        root.placed = tall > 0 && win.exclusionMode !== undefined && win.height >= tall
        if (!root.placed) {
            root.room = 284
            root.up = false
            return
        }
        const y = root.mapToItem(null, 0, 0).y
        const above = y - root.gap - root.edgePad
        const below = win.height - y - root.height - root.gap - root.edgePad
        root.up = below < Math.min(root.wantH, 3 * (root.itemH + root.gap) - root.gap) && above > below
        const step = root.itemH + root.gap
        root.room = Math.max(1, Math.floor(((root.up ? above : below) + root.gap) / step)) * step - root.gap
    }

    property bool expanded: false
    property real reveal: 0
    readonly property real openT: root.expanded ? 1 : 0

    function open() {
        if (root.expanded || root.count === 0)
            return
        if (!root.expandsInline && !root._holding) {
            root._heldBefore = GlobalStates.panelHold
            root._holdTouched = false
            GlobalStates.panelHold = true
            root._holding = true
        }
        if (!root.expandsInline && !root.isListClicked)
            root.fitRoom()
        root.isListClicked = true
        root.expanded = true
        closeAnim.stop()
        openAnim.start()
        root.listClicked()
    }

    function close() {
        if (!root.expanded)
            return
        root.expanded = false
        openAnim.stop()
        closeAnim.start()
    }

    function choose(i) {
        const l = root.list ?? []
        if (i < 0 || i >= l.length)
            return
        root._picked = l[i].name
        pickedTimer.restart()
        root.listChildClicked(l[i])
        root.close()
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "reveal"
        to: 1
        duration: M3Motion.scaled(220)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "reveal"
        to: 0
        duration: M3Motion.scaled(200)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
        onFinished: if (!root.expanded) root.isListClicked = false
    }

    property bool _holding: false
    property bool _heldBefore: false
    property bool _holdTouched: false
    function release() {
        if (!root._holding)
            return
        root._holding = false
        if (!root._heldBefore && !root._holdTouched)
            GlobalStates.panelHold = false
    }
    Connections {
        target: GlobalStates
        enabled: root._holding
        function onPanelHoldChanged() { root._holdTouched = true }
    }
    onIsListClickedChanged: if (!root.isListClicked) root.release()
    Component.onDestruction: root.release()

    readonly property real headCorner: root.up ? root.cornerB : root.fh / 2
    readonly property real tailCorner: root.up ? root.fh / 2 : root.cornerB
    property real cornerB: root.expanded ? 4 : root.fh / 2
    Behavior on cornerB {
        NumberAnimation {
            duration: M3Motion.scaled(200)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
        }
    }

    component ListBody: Item {
        id: body
        required property Item dd
        signal chosen(int index)
        signal dismissed

        ListView {
            id: listView
            anchors.fill: parent
            model: body.dd.list
            spacing: body.dd.gap
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: body.dd.selectedIndex
            keyNavigationEnabled: true
            focus: true

            Component.onCompleted: {
                const rows = Math.max(1, Math.round((listView.height + body.dd.gap) / (body.dd.itemH + body.dd.gap)))
                const top = Math.min(body.dd.count - rows, body.dd.selectedIndex - Math.floor((rows - 1) / 2))
                if (top > 0)
                    listView.positionViewAtIndex(top, ListView.Beginning)
                listView.forceActiveFocus()
            }

            Keys.onReturnPressed: body.chosen(listView.currentIndex)
            Keys.onEnterPressed: body.chosen(listView.currentIndex)
            Keys.onEscapePressed: body.dismissed()

            GlideHover {
                id: optionGlide
                z: 10
                color: Qt.alpha(Colors.surfaceText, 0.08)
                track: listView.count + listView.width
            }

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: row.index === body.dd.selectedIndex
                readonly property bool first: row.index === 0
                readonly property bool last: row.index === body.dd.count - 1
                readonly property bool keyed: listView.activeFocus && row.index === listView.currentIndex && !row.selected
                readonly property bool hot: itemArea.containsMouse || row.keyed
                onHotChanged: optionGlide.hover(rowBg, row.hot)
                Component.onDestruction: optionGlide.hover(rowBg, false)

                width: ListView.view.width
                height: body.dd.itemH
                readonly property real edgeDist: body.dd.up ? listView.contentY + listView.height - row.y - row.height : row.y - listView.contentY
                readonly property real delay: Math.min(8, Math.max(0, row.edgeDist / (body.dd.itemH + body.dd.gap))) * 0.07
                opacity: Math.max(0, Math.min(1, (body.dd.reveal * 1.3 - 0.2 - row.delay) / 0.4))

                Rectangle {
                    id: rowBg
                    anchors.fill: parent
                    readonly property real inner: row.selected ? 12 : 4
                    readonly property real outer: Math.max(rowBg.inner, body.dd.bottomR)
                    readonly property real headR: row.first && body.dd.up ? rowBg.outer : rowBg.inner
                    readonly property real tailR: row.last && !body.dd.up ? rowBg.outer : rowBg.inner
                    topLeftRadius: rowBg.headR
                    topRightRadius: rowBg.headR
                    bottomLeftRadius: rowBg.tailR
                    bottomRightRadius: rowBg.tailR
                    color: row.selected ? Colors.tertiaryContainer : body.dd.color
                    Behavior on color { EffectsColorAnim {} }

                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        anchors.fill: parent
                        topLeftRadius: parent.topLeftRadius
                        topRightRadius: parent.topRightRadius
                        bottomLeftRadius: parent.bottomLeftRadius
                        bottomRightRadius: parent.bottomRightRadius
                        color: row.selected ? Colors.tertiaryContainerText : Colors.surfaceText
                        opacity: itemArea.pressed ? 0.12 : (itemArea.containsMouse || row.keyed) && !optionGlide.enabledGlide ? 0.08 : 0
                        Behavior on opacity { EffectsAnim { speed: "fast" } }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 10

                    MaterialIconSymbol {
                        visible: (row.modelData?.icon ?? "") !== ""
                        content: row.modelData?.icon ?? ""
                        iconSize: 18
                        customColor: row.selected ? Colors.tertiaryContainerText : Colors.surfaceVariantText
                    }

                    CustomText {
                        Layout.fillWidth: true
                        content: row.modelData?.name ?? ""
                        size: 12
                        weight: row.selected ? 600 : 500
                        elide: Text.ElideRight
                        customColor: row.selected ? Colors.tertiaryContainerText : Colors.surfaceText
                    }

                    MaterialIconSymbol {
                        visible: row.selected
                        content: "check"
                        iconSize: 18
                        customColor: Colors.tertiaryContainerText
                    }
                }

                MouseArea {
                    id: itemArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: listView.currentIndex = row.index
                    onClicked: body.chosen(row.index)
                }
            }
        }
    }

    Item {
        id: field
        width: parent.width
        height: root.fh

        RowLayout {
            anchors.fill: parent
            spacing: 2

            Rectangle {
                id: labelSeg
                Layout.fillWidth: true
                Layout.fillHeight: true
                topLeftRadius: root.headCorner
                bottomLeftRadius: root.tailCorner
                topRightRadius: 4
                bottomRightRadius: 4
                color: root.color
                clip: true

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    topLeftRadius: parent.topLeftRadius
                    bottomLeftRadius: parent.bottomLeftRadius
                    topRightRadius: 4
                    bottomRightRadius: 4
                    color: Colors.surfaceText
                    opacity: fieldArea.pressed ? 0.12 : fieldArea.containsMouse || root.expanded ? 0.08 : 0
                    Behavior on opacity { EffectsAnim { speed: "fast" } }
                }

                CustomText {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    content: root.shownName
                    size: 12
                    weight: 600
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 36
                topLeftRadius: 4
                bottomLeftRadius: 4
                topRightRadius: root.headCorner
                bottomRightRadius: root.tailCorner
                color: root.expanded ? Colors.secondaryContainer : root.color
                Behavior on color { EffectsColorAnim {} }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    topLeftRadius: 4
                    bottomLeftRadius: 4
                    topRightRadius: parent.topRightRadius
                    bottomRightRadius: parent.bottomRightRadius
                    color: Colors.surfaceText
                    opacity: fieldArea.pressed ? 0.12 : fieldArea.containsMouse ? 0.08 : 0
                    Behavior on opacity { EffectsAnim { speed: "fast" } }
                }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: "keyboard_arrow_down"
                    iconSize: 20
                    customColor: root.expanded ? Colors.secondaryContainerText : Colors.surfaceText
                    rotation: root.openT * 180
                    Behavior on rotation {
                        NumberAnimation {
                            duration: M3Motion.scaled(220)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: [0.4, 0.0, 0.2, 1.0, 1, 1]
                        }
                    }
                }
            }
        }

        MouseArea {
            id: fieldArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.count > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.expanded ? root.close() : root.open()
        }
    }

    Item {
        id: inlineClip
        visible: root.expandsInline && root.reveal > 0
        y: root.fh + root.gap
        width: parent.width
        height: root.fullH * root.reveal
        clip: true

        Loader {
            active: root.expandsInline && root.isListClicked
            width: parent.width
            height: root.fullH
            sourceComponent: ListBody {
                dd: root
                onChosen: i => root.choose(i)
                onDismissed: root.close()
            }
        }
    }

    Loader {
        id: listLoader
        active: !root.expandsInline && root.isListClicked
        sourceComponent: PopupWindow {
            id: popup

            readonly property real shadowPad: root.edgePad

            anchor.window: root.QsWindow.window
            anchor.rect.x: root.mapToItem(null, 0, 0).x - popup.shadowPad
            anchor.rect.y: root.mapToItem(null, 0, 0).y + (popup.shadowPad - root.gap)
            anchor.rect.width: root.width + popup.shadowPad * 2
            anchor.rect.height: Math.max(1, root.height - 2 * (popup.shadowPad - root.gap))
            anchor.edges: (root.up ? Edges.Top : Edges.Bottom) | Edges.Left
            anchor.gravity: (root.up ? Edges.Top : Edges.Bottom) | Edges.Right
            anchor.adjustment: root.placed ? PopupAdjustment.SlideX : PopupAdjustment.FlipY | PopupAdjustment.SlideX

            visible: true
            color: "transparent"
            implicitWidth: root.width + popup.shadowPad * 2
            implicitHeight: root.fullH + popup.shadowPad * 2

            HyprlandFocusGrab {
                active: true
                windows: [QsWindow.window]
                onCleared: root.close()
            }

            Item {
                id: frame
                x: popup.shadowPad
                y: popup.shadowPad + (root.up ? root.fullH * (1 - root.reveal) : 0)
                width: root.width
                height: root.fullH * root.reveal

                RectangularShadow {
                    anchors.fill: backing
                    radius: 8
                    blur: 12
                    spread: 0
                    offset.y: 3
                    color: Qt.alpha(Colors.shadow ?? "#000000", 0.3)
                    opacity: root.reveal
                }

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: backing
                    anchors.fill: parent
                    topLeftRadius: root.up ? root.bottomR : 4
                    topRightRadius: root.up ? root.bottomR : 4
                    bottomLeftRadius: root.up ? 4 : root.bottomR
                    bottomRightRadius: root.up ? 4 : root.bottomR
                    color: Colors.surfaceContainerLow
                    opacity: Math.min(1, root.reveal * 2)
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    ListBody {
                        dd: root
                        y: root.up ? parent.height - root.fullH : 0
                        width: parent.width
                        height: root.fullH
                        onChosen: i => root.choose(i)
                        onDismissed: root.close()
                    }
                }
            }
        }
    }
}
