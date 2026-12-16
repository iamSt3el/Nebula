import QtQuick
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.settings

Item {
    id: morph

    default property alias content: contentHolder.data

    property real srcWidth: 80
    property real srcHeight: 30
    property real srcRadius: 15
    property real srcX: (morph.width - morph.srcWidth) / 2
    property real srcY: 0

    property real contentHeight: 0
    property real cardRadius: 24
    property color cardColor: Colors.surface
    property color srcColor: morph.cardColor
    property string srcIcon: ""
    property color srcIconColor: "transparent"
    property bool rideContent: false
    property real cardBorderWidth: 0
    property color cardBorderColor: "transparent"

    property bool opened: false
    property bool wanted: false
    property bool fadeCard: false

    property real posT: 0
    property real timeT: 0
    readonly property bool contentVisible: morph.opened && morph.timeT >= 0.3
    readonly property bool settled: morph.opened && morph.timeT >= 1

    readonly property int morphDuration: M3Motion.spatialDuration("default")
    property var morphCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
    property var closeCurve: morph.morphCurve
    property real closeSpeed: 1
    property bool closeFade: false

    property bool animateHeight: true
    property real openHeight: morph.contentHeight
    Behavior on openHeight {
        enabled: morph.settled && morph.animateHeight
        NumberAnimation {
            duration: morph.morphDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: morph.morphCurve
        }
    }

    readonly property real contentT: {
        const t = morph.timeT
        if (morph.opened) {
            const x = Math.max(0, Math.min(1, (t - 0.22) / 0.44))
            return 1 - Math.pow(1 - x, 3)
        }
        return Math.max(0, Math.min(1, (t - 0.76) / 0.24))
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t)
    }

    signal closeFinished

    implicitHeight: morph.contentHeight

    function open() {
        morph.wanted = true
        Qt.callLater(morph.settle)
    }

    function close() {
        if (!morph.wanted)
            return
        morph.wanted = false
        if (morph.opened) {
            morph.opened = false
            morph.run(0)
        } else {
            Qt.callLater(morph.settle)
        }
    }

    function settle() {
        if (morph.wanted) {
            if (!morph.opened) {
                morph.opened = true
                morph.run(1)
            }
        } else if (!morph.opened && !drive.running) {
            morph.closeFinished()
        }
    }

    function run(to) {
        drive.stop()
        const span = Math.abs(to - morph.timeT)
        if (span <= 0) {
            morph.posT = to
            if (to === 0)
                morph.closeFinished()
            return
        }
        const ms = Math.max(1, morph.morphDuration * span / (to === 0 ? Math.max(0.1, morph.closeSpeed) : 1))
        posAnim.easing.bezierCurve = to === 0 ? morph.closeCurve : morph.morphCurve
        posAnim.from = morph.posT
        posAnim.to = to
        posAnim.duration = ms
        timeAnim.from = morph.timeT
        timeAnim.to = to
        timeAnim.duration = ms
        drive.start()
    }

    ParallelAnimation {
        id: drive
        onFinished: if (!morph.opened) morph.closeFinished()

        NumberAnimation {
            id: posAnim
            target: morph
            property: "posT"
            easing.type: Easing.BezierSpline
        }
        NumberAnimation {
            id: timeAnim
            target: morph
            property: "timeT"
            easing.type: Easing.Linear
        }
    }

    ClippingRectangle {
        id: card

        width: morph.srcWidth + (morph.width - morph.srcWidth) * morph.posT
        height: morph.srcHeight + (morph.openHeight - morph.srcHeight) * morph.posT
        x: morph.srcX * (1 - morph.posT)
        y: morph.srcY * (1 - morph.posT)
        radius: Math.max(0, Math.min(card.width / 2, card.height / 2,
            morph.srcRadius + (morph.cardRadius - morph.srcRadius) * morph.posT))
        color: morph.mix(morph.srcColor, morph.cardColor, Math.max(0, Math.min(1, morph.timeT / 0.35)))
        contentUnderBorder: true

        border.width: morph.cardBorderWidth
        border.color: morph.cardBorderColor

        opacity: morph.fadeCard ? (morph.opened ? 1 : 0)
            : morph.closeFade && !morph.opened ? Math.min(1, morph.timeT / 0.25) : 1
        Behavior on opacity {
            enabled: morph.fadeCard
            NumberAnimation {
                duration: morph.morphDuration * 0.366
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0, 0, 0.6, 1, 1, 1]
            }
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            visible: morph.srcIcon !== "" && opacity > 0.01
            opacity: 1 - Math.max(0, Math.min(1, morph.timeT / 0.2))
            content: morph.srcIcon
            iconSize: 20
            customColor: morph.srcIconColor
        }

        Item {
            id: contentHolder
            width: morph.width
            height: morph.contentHeight
            x: (card.width - contentHolder.width) / 2
            y: morph.rideContent ? Math.round((morph.opened ? 14 : 6) * (1 - morph.contentT)) : 0

            opacity: morph.rideContent ? morph.contentT : morph.contentVisible ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                enabled: !morph.rideContent
                NumberAnimation {
                    duration: morph.contentVisible ? morph.morphDuration * 0.366
                                                   : morph.morphDuration * 0.3
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: morph.contentVisible ? [0, 0, 0.6, 1, 1, 1]
                                                             : [0.4, 0, 1, 1, 1, 1]
                }
            }
        }
    }
}
