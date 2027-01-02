pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.LockScreen as L

Rectangle {
    id: picker

    property string title: "Lock screen"
    property string lockStyle: "veil"
    property string loginStyle: "veil"
    property bool login: false
    property Flickable flick: null
    default property alias content: body.data

    signal picked(string side, string style)

    readonly property bool isStageCard: true
    readonly property bool open: true
    readonly property var styles: L.LockCatalog.variants
    readonly property string side: picker.login ? picker.look : "lock"
    readonly property string current: picker.side === "lock" ? picker.lockStyle : picker.loginStyle
    readonly property int sel: L.LockCatalog.indexOf(picker.current)
    readonly property bool same: picker.login && picker.lockStyle === picker.loginStyle

    property string look: "lock"
    property string before: ""
    property int dir: 1
    property var how: null
    property bool started: false
    property bool placed: false
    property Item prior: null
    property int thumbsUpTo: -1
    property int firstThumb: 0

    readonly property real w: Math.max(200, picker.width - 20)
    readonly property bool compact: picker.w < 480
    readonly property int slim: picker.login ? Math.max(74, Math.round(picker.w * 0.2)) : 0
    readonly property int wide: picker.login ? picker.w - 6 - picker.slim : picker.w
    readonly property int viewH: Math.round(picker.wide * 0.5625)
    readonly property int headH: 34
    readonly property real bigW: Math.max(picker.compact ? 96 : 150,
        Math.round((picker.w - (picker.styles.length - 1) * 6) / picker.styles.length * 1.2))
    readonly property real smallW: (picker.w - picker.bigW - (picker.styles.length - 1) * 6) / (picker.styles.length - 1)
    readonly property bool seen: picker.visible && picker.Window.visibility !== Window.Hidden
        && (!picker.flick || picker.flick.contentY < picker.y + picker.headH + picker.viewH)

    property real openT: picker.side === "lock" ? 1 : 0
    readonly property int loginW: Math.round(picker.slim + (picker.wide - picker.slim) * (1 - picker.openT))
    readonly property int lockX: picker.login ? picker.loginW + 6 : 0

    Behavior on openT {
        enabled: picker.placed
        SpatialAnim {}
    }

    function turn(i) {
        return i === picker.firstThumb ? 0 : i < picker.firstThumb ? i + 1 : i
    }

    function thumbX(i) {
        return i <= picker.sel ? i * (picker.smallW + 6) : (i - 1) * (picker.smallW + 6) + picker.bigW + 6
    }

    function thumbW(i) {
        return i === picker.sel ? picker.bigW : picker.smallW
    }

    function viewOf(name) {
        return name === "lock" ? lockView : loginView
    }

    function styleOf(name) {
        return name === "lock" ? picker.lockStyle : picker.loginStyle
    }

    function begin() {
        picker.firstThumb = picker.sel
        picker.started = true
        picker.replay()
        if (picker.login)
            picker.viewOf(picker.side === "lock" ? "login" : "lock").show(picker.styleOf(picker.side === "lock" ? "login" : "lock"), false)
        thumbStart.start()
    }

    function replay() {
        picker.viewOf(picker.side).show(picker.current, true)
    }

    function openSide(name) {
        if (name === picker.side) {
            picker.replay()
            return
        }
        picker.dir = name === "lock" ? 1 : -1
        picker.look = name
        picker.replay()
    }

    function choose(i) {
        const next = picker.styles[(i + picker.styles.length) % picker.styles.length].value
        if (next === picker.current) {
            picker.replay()
            return
        }
        picker.before = ""
        picker.dir = L.LockCatalog.indexOf(next) > picker.sel ? 1 : -1
        const at = strip.mapToItem(picker.viewOf(picker.side), picker.thumbX(L.LockCatalog.indexOf(next)), 0)
        picker.how = { kind: "rise", x: Math.max(0, Math.min(picker.wide - picker.smallW, at.x)), width: picker.smallW }
        picker.picked(picker.side, next)
        picker.how = null
    }

    function toggleBoth() {
        const other = picker.side === "lock" ? "login" : "lock"
        if (picker.same && picker.before === "") {
            picker.openSide(other)
            return
        }
        const back = picker.same
        const next = back ? picker.before : picker.current
        picker.before = back ? "" : picker.styleOf(other)
        picker.how = { kind: "pour", dir: (other === "login") !== back ? 1 : -1 }
        picker.picked(other, next)
        picker.how = null
    }

    function moved(name) {
        if (picker.started && (name === "lock" || picker.login))
            picker.viewOf(name).show(picker.styleOf(name), name === picker.side && picker.seen, picker.how)
    }

    function enlarge() {
        if (largeLoader.sourceComponent)
            return
        picker.prior = picker.Window.activeFocusItem
        largeLoader.sourceComponent = largeComp
    }

    function shrunk() {
        largeLoader.sourceComponent = null
        if (picker.prior)
            picker.prior.forceActiveFocus()
        picker.prior = null
    }

    onLockStyleChanged: picker.moved("lock")
    onLoginStyleChanged: picker.moved("login")
    onLoginChanged: if (picker.started && picker.login) loginView.show(picker.loginStyle, false)
    onSeenChanged: {
        if (!picker.started)
            return
        if (picker.seen) {
            picker.replay()
        } else {
            lockView.rest()
            loginView.rest()
        }
    }

    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    Layout.fillWidth: true
    implicitHeight: body.y + body.implicitHeight + 10
    radius: 28
    color: Colors.surfaceContainer

    Timer {
        interval: 380
        running: picker.visible && picker.width > 0 && !picker.started
        onTriggered: {
            picker.placed = true
            picker.begin()
        }
    }

    Timer {
        id: thumbStart
        interval: 500
        onTriggered: picker.thumbsUpTo = 0
    }

    Item {
        id: duo
        x: 10
        y: 6
        width: picker.w
        height: picker.headH + picker.viewH

        LockPickerView {
            id: loginView
            y: picker.headH
            width: picker.loginW
            height: picker.viewH
            visible: picker.login
            greeter: true
            fullWidth: picker.wide
            corner: loginArea.containsMouse && picker.side !== "login" ? 30 : 20
            Behavior on corner { SpatialAnim { speed: "fast" } }
        }

        LockPickerView {
            id: lockView
            x: picker.lockX
            y: picker.headH
            width: picker.w - picker.lockX
            height: picker.viewH
            fullWidth: picker.wide
            corner: lockArea.containsMouse && picker.side !== "lock" ? 30 : 20
            Behavior on corner { SpatialAnim { speed: "fast" } }
        }

        Repeater {
            model: [{ side: "login", icon: "login", label: "Login" }, { side: "lock", icon: "lock", label: "Lock" }]

            Row {
                id: tag
                required property var modelData
                readonly property bool active: picker.side === tag.modelData.side
                readonly property color ink: tag.active ? Colors.primary : Colors.outline
                visible: tag.modelData.side === "lock" || picker.login
                x: (tag.modelData.side === "lock" ? picker.lockX : 0) + 8
                height: picker.headH
                spacing: 7

                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: tag.modelData.icon
                    iconSize: 17
                    fill: 1
                    customColor: tag.ink
                }

                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: tag.modelData.label + (picker.slim >= 124 || !picker.login ? " screen" : "")
                    size: 13
                    weight: 600
                    customColor: tag.ink
                }
            }
        }

        MouseArea {
            id: loginArea
            width: picker.loginW
            height: parent.height
            enabled: picker.login
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: picker.openSide("login")
        }

        MouseArea {
            id: lockArea
            x: picker.lockX
            width: parent.width - picker.lockX
            height: parent.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: picker.openSide("lock")
        }

        Rectangle {
            id: knot
            property real grown: picker.same ? 1 : 0
            readonly property int d: Math.round((14 + 36 * knot.grown) / 2) * 2
            Behavior on grown { SpatialAnim { speed: "fast" } }
            visible: knot.grown > 0.01
            opacity: Math.min(1, knot.grown * 2)
            x: picker.lockX - 3 - knot.d / 2
            y: picker.headH + Math.round(picker.viewH / 2) - knot.d / 2
            width: knot.d
            height: knot.d
            radius: knot.d / 2
            color: Colors.primary
            border.width: 5
            border.color: picker.color

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: "link"
                iconSize: 20
                opacity: Math.max(0, knot.grown * 2 - 1)
                customColor: Colors.primaryText
            }
        }
    }

    RowLayout {
        id: caption
        x: 20
        y: duo.y + duo.height + 12
        width: picker.w - 14
        height: 48
        spacing: 8

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            LockPickerName {
                Layout.fillWidth: true
                content: picker.styles[picker.sel].label
                dir: picker.dir
                size: 22
                family: SettingsConfig.general.displayFont ?? "Rubik"
                ink: Colors.surfaceText
            }

            LockPickerName {
                Layout.fillWidth: true
                content: picker.styles[picker.sel].blurb
                dir: picker.dir
                size: 12
                ink: Colors.outline
            }
        }

        M3IconButton {
            icon: "replay"
            tip: "Play again"
            onClicked: picker.replay()
        }

        M3IconButton {
            icon: "open_in_full"
            tip: "Show it large"
            onClicked: picker.enlarge()
        }

        M3Button {
            id: bothButton
            property real room: bothButton.implicitWidth
            Behavior on room { enabled: picker.placed; SpatialAnim { speed: "fast" } }
            Layout.preferredWidth: Math.round(bothButton.room)
            visible: picker.login
            variant: "tonal"
            toggled: picker.same
            icon: "link"
            label: picker.compact ? "Both" : picker.same ? "Same on both" : "Use for both"
            onClicked: picker.toggleBoth()
        }
    }

    Item {
        id: strip
        x: 10
        y: caption.y + caption.height + 14
        width: picker.w
        height: 110
        activeFocusOnTab: true

        Keys.onLeftPressed: picker.choose(picker.sel - 1)
        Keys.onRightPressed: picker.choose(picker.sel + 1)

        Repeater {
            model: picker.styles

            LockPickerThumb {
                id: thumb
                required property var modelData
                required property int index
                entry: thumb.modelData
                current: thumb.index === picker.sel
                greeter: picker.side === "login"
                wanted: picker.turn(thumb.index) <= picker.thumbsUpTo
                named: !picker.compact
                fullWidth: picker.bigW
                x: picker.thumbX(thumb.index)
                width: picker.thumbW(thumb.index)
                height: strip.height
                onLoadedChanged: if (thumb.loaded && picker.thumbsUpTo === picker.turn(thumb.index)) picker.thumbsUpTo++
                onClicked: {
                    strip.forceActiveFocus()
                    picker.choose(thumb.index)
                }

                Behavior on x { enabled: picker.placed; SpatialAnim {} }
                Behavior on width { enabled: picker.placed; SpatialAnim {} }
            }
        }

        Rectangle {
            id: ring
            property real l: picker.thumbX(picker.sel)
            property real r: picker.thumbX(picker.sel) + picker.bigW
            x: Math.round(ring.l) - 4
            y: -4
            width: Math.round(ring.r) - Math.round(ring.l) + 8
            height: 90
            radius: 26
            color: "transparent"
            border.width: strip.activeFocus ? 4 : 3
            border.color: Colors.primary

            Behavior on l {
                enabled: picker.placed
                NumberAnimation {
                    duration: M3Motion.scaled(picker.dir > 0 ? 520 : 300)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3Motion.morph.curve
                }
            }
            Behavior on r {
                enabled: picker.placed
                NumberAnimation {
                    duration: M3Motion.scaled(picker.dir > 0 ? 300 : 520)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: M3Motion.morph.curve
                }
            }
        }

        Repeater {
            model: ["login", "lock"]

            Rectangle {
                id: pin
                required property string modelData
                readonly property int at: L.LockCatalog.indexOf(picker.styleOf(pin.modelData))
                readonly property bool roomy: picker.thumbW(pin.at) > 70
                readonly property int step: picker.same && pin.modelData === "login" ? 28 : 0
                visible: pin.modelData === "lock" || picker.login
                x: Math.round(picker.thumbX(pin.at) + picker.thumbW(pin.at)) - 36 - (pin.roomy ? pin.step : 0)
                y: 4 + (pin.roomy ? 0 : pin.step)
                width: 32
                height: 32
                radius: 16
                color: pin.modelData === "lock" ? Colors.primary : Colors.tertiary
                border.width: 3
                border.color: picker.color

                Behavior on x { enabled: picker.placed; SpatialAnim {} }
                Behavior on y { enabled: picker.placed; SpatialAnim {} }

                MaterialIconSymbol {
                    anchors.centerIn: parent
                    content: pin.modelData
                    iconSize: 16
                    fill: 1
                    customColor: pin.modelData === "lock" ? Colors.primaryText : Colors.tertiaryText
                }
            }
        }
    }

    ColumnLayout {
        id: body
        readonly property bool stageDense: true
        readonly property bool stageCardBody: true
        x: 10
        y: strip.y + strip.height + 6
        width: picker.w
        spacing: 3
    }

    Component {
        id: largeComp

        LockPickerLarge {
            from: picker.viewOf(picker.side)
            style: picker.current
            greeter: picker.side === "login"
            onClosed: Qt.callLater(picker.shrunk)
        }
    }

    Loader {
        id: largeLoader
        parent: picker.Window.contentItem ?? picker
        anchors.fill: parent
        z: 300
    }
}
