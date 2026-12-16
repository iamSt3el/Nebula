import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Bar

Item {
    id: osdRoot
    implicitWidth: 300
    implicitHeight: 64

    property bool vertical: false
    property real pad: 8
    property real outerRadius: -1
    readonly property var kinds: GlobalStates.osdKinds.length > 0 ? GlobalStates.osdKinds : [GlobalStates.osdKind]
    readonly property bool expressive: (BarLayout.opt("osd", "style") ?? "expressive") !== "fill"

    property int settledCount: 1

    ListModel { id: kindModel }

    function syncKinds() {
        const ks = osdRoot.kinds
        let extends_ = kindModel.count <= ks.length
        for (let i = 0; extends_ && i < kindModel.count; i++) {
            if (kindModel.get(i).kind !== ks[i])
                extends_ = false
        }
        if (!extends_)
            kindModel.clear()
        for (let i = kindModel.count; i < ks.length; i++)
            kindModel.append({ kind: ks[i] })
        Qt.callLater(() => osdRoot.settledCount = kindModel.count)
    }

    onKindsChanged: osdRoot.syncKinds()
    Component.onCompleted: osdRoot.syncKinds()

    HoverHandler {
        onHoveredChanged: GlobalStates.osdHeld = hovered
    }

    opacity: 0
    NumberAnimation on opacity { from: 0; to: 1; duration: 220; running: true; easing.type: Easing.OutCubic }

    Rectangle {
        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
        anchors.fill: parent
        visible: osdRoot.expressive
        radius: osdRoot.outerRadius >= 0 ? osdRoot.outerRadius : Math.min(width, height) / 2
        color: Colors.surface
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: osdRoot.pad
        spacing: 8

        Repeater {
            model: kindModel
            delegate: Loader {
                id: slotLoader
                required property string kind
                required property int index
                property bool fresh: slotLoader.index > 0 && slotLoader.index >= osdRoot.settledCount && M3Motion.speed > 0
                property real enter: slotLoader.fresh ? 0 : 1
                property bool swept: !slotLoader.fresh
                Layout.fillWidth: true
                Layout.fillHeight: true
                opacity: Math.min(1, slotLoader.enter * 1.6)
                transform: Translate { x: -(1 - slotLoader.enter) * 28 }
                sourceComponent: osdRoot.expressive ? expressiveComp : fillComp
                Component.onCompleted: {
                    slotLoader.fresh = slotLoader.fresh
                    if (slotLoader.fresh)
                        entrance.start()
                }

                ParallelAnimation {
                    id: entrance
                    NumberAnimation {
                        target: slotLoader; property: "enter"; from: 0; to: 1
                        duration: M3Motion.scaled(420)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: M3Motion.scaled(140) }
                        ScriptAction { script: slotLoader.swept = true }
                    }
                }
            }
        }
    }

    Component {
        id: fillComp
        FillPill {}
    }

    Component {
        id: expressiveComp
        ExpressivePill {}
    }

    component ExpressivePill: Item {
        id: ex
        property string kind: parent && parent.kind ? parent.kind : "volume"
        property real sweep: parent && parent.swept === false ? 0 : 1
        readonly property bool bright: ex.kind === "brightness"
        readonly property var monitor: ServiceBrightness.changedMonitor
        readonly property bool muted: !ex.bright && ServicePipewire.muted
        readonly property real level: ex.bright
            ? Math.max(0, Math.min(1, ex.monitor?.brightness ?? 0))
            : Math.max(0, Math.min(1, ServicePipewire.volume))
        readonly property string glyph: ex.bright
            ? (ex.level > 0.66 ? "brightness_7" : ex.level > 0.33 ? "brightness_6" : "brightness_5")
            : ex.muted ? "volume_off"
            : ex.level > 0.6 ? "volume_up"
            : ex.level > 0.2 ? "volume_down"
            : "volume_mute"
        readonly property string topGlyph: ex.bright ? "light_mode" : ex.muted ? "volume_off" : "volume_up"
        readonly property bool vert: osdRoot.vertical

        readonly property real cross: ex.vert ? ex.width : ex.height
        readonly property real along: ex.vert ? ex.height : ex.width
        readonly property real btnSize: ex.cross
        readonly property real btnGap: Math.round(ex.cross / 4)
        readonly property real footSize: Math.round(ex.cross / 2)
        readonly property real footGap: Math.round(ex.cross / 6)
        readonly property real trackStart: ex.btnSize + ex.btnGap
        readonly property real trackLen: Math.max(0, ex.along - ex.trackStart - ex.footGap - ex.footSize)

        function setLevel(v) {
            const c = Math.max(0, Math.min(1, v))
            if (ex.bright)
                ex.monitor?.setBrightness(c)
            else
                ServicePipewire.setVolume(c)
        }

        Rectangle {
            id: topBtn
            x: ex.vert ? (ex.width - ex.btnSize) / 2 : 0
            y: ex.vert ? 0 : (ex.height - ex.btnSize) / 2
            width: ex.btnSize
            height: ex.btnSize
            radius: topArea.containsMouse && !ex.bright ? ex.btnSize * 0.3 : ex.btnSize / 2
            color: ex.muted ? Colors.surfaceContainerHighest : ex.bright ? Colors.tertiary : Colors.primary
            Behavior on radius { SpatialAnim { speed: "fast" } }
            Behavior on color { ColorAnimation { duration: 160 } }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: ex.topGlyph
                iconSize: Math.round(ex.btnSize / 2)
                fill: 1
                customColor: ex.muted ? Colors.surfaceText : ex.bright ? Colors.tertiaryText : Colors.primaryText
            }

            MouseArea {
                id: topArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: !ex.bright
                cursorShape: Qt.PointingHandCursor
                onClicked: ServicePipewire.toggleMute()
            }
        }

        ExpressiveSlider {
            x: ex.vert ? 0 : ex.trackStart
            y: ex.vert ? ex.trackStart : 0
            width: ex.vert ? ex.width : ex.trackLen
            height: ex.vert ? ex.trackLen : ex.height
            vertical: ex.vert
            value: ex.level * ex.sweep
            muted: ex.muted
            glyph: ex.glyph
            accent: ex.bright ? Colors.tertiary : Colors.primary
            onAccent: ex.bright ? Colors.tertiaryText : Colors.primaryText
            onMoved: v => ex.setLevel(v)
        }

        Item {
            x: ex.vert ? (ex.width - ex.footSize) / 2 : ex.along - ex.footSize
            y: ex.vert ? ex.along - ex.footSize : (ex.height - ex.footSize) / 2
            width: ex.footSize
            height: ex.footSize

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.alpha(Colors.surfaceText, footArea.containsMouse ? 0.1 : 0)
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            Rectangle {
                anchors.centerIn: parent
                width: ex.vert ? Math.round(ex.footSize * 0.6) : 4
                height: ex.vert ? 4 : Math.round(ex.footSize * 0.6)
                radius: 2
                color: footArea.containsMouse ? Colors.surfaceText : Colors.outline
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            MouseArea {
                id: footArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const target = ex.bright ? "brightness" : "sound"
                    GlobalStates.osdHeld = false
                    GlobalStates.osdOpen = false
                    GlobalStates.openPanel(target)
                }
            }
        }
    }

    component PillInk: Item {
        id: ink
        property string glyph: ""
        property string name: ""
        property string value: ""
        property color ink: Colors.surfaceText
        property color valueInk: Colors.surfaceText

        RowLayout {
            visible: !osdRoot.vertical
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 16
            spacing: 10

            MaterialIconSymbol {
                content: ink.glyph
                iconSize: 22
                customColor: ink.ink
            }
            CustomText {
                Layout.fillWidth: true
                content: ink.name
                size: 14
                weight: 500
                customColor: ink.ink
            }
            CustomText {
                content: ink.value
                size: 16
                weight: 700
                customColor: ink.valueInk
            }
        }

        ColumnLayout {
            visible: osdRoot.vertical
            anchors.fill: parent
            anchors.topMargin: 12
            anchors.bottomMargin: 12
            spacing: 0

            CustomText {
                Layout.alignment: Qt.AlignHCenter
                content: ink.value
                size: 13
                weight: 700
                customColor: ink.valueInk
            }
            Item { Layout.fillHeight: true }
            MaterialIconSymbol {
                Layout.alignment: Qt.AlignHCenter
                content: ink.glyph
                iconSize: 20
                customColor: ink.ink
            }
        }
    }

    component FillPill: Item {
        id: pill
        property string kind: parent && parent.kind ? parent.kind : "volume"
        property real sweep: parent && parent.swept === false ? 0 : 1
        readonly property bool bright: pill.kind === "brightness"
        readonly property bool muted: !pill.bright && ServicePipewire.muted
        readonly property real level: pill.bright
            ? Math.max(0, Math.min(1, ServiceBrightness.changedMonitor?.brightness ?? 0))
            : Math.max(0, Math.min(1, ServicePipewire.volume))
        readonly property string glyph: pill.bright
            ? (pill.level > 0.66 ? "brightness_7" : pill.level > 0.33 ? "brightness_6" : "brightness_5")
            : pill.muted ? "volume_off"
            : pill.level > 0.6 ? "volume_up"
            : pill.level > 0.2 ? "volume_down"
            : "volume_mute"
        readonly property string name: pill.muted ? "Muted"
            : pill.bright ? "Display"
            : (ServicePipewire.sink?.nickname || ServicePipewire.sink?.description || "Volume")
        readonly property string value: String(Math.round(pill.level * 100))
        readonly property color fillColor: pill.muted ? Colors.outlineVariant : pill.bright ? Colors.tertiary : Colors.primary
        readonly property color inkOn: pill.muted ? Colors.surfaceText : pill.bright ? Colors.tertiaryText : Colors.primaryText
        readonly property color inkOff: pill.muted ? Colors.error : Colors.surfaceText
        readonly property real r: osdRoot.outerRadius >= 0
            ? Math.max(4, Math.min(osdRoot.outerRadius - osdRoot.pad, Math.min(pill.width, pill.height) / 2))
            : (osdRoot.vertical ? pill.width / 2 : pill.height / 2)
        readonly property real along: osdRoot.vertical ? pill.height : pill.width

        property real shown: pill.level * pill.sweep
        Behavior on shown { SpatialAnim { speed: "fast" } }
        readonly property real fillLen: Math.round(Math.max(0, Math.min(1, pill.shown)) * pill.along)
        readonly property real lead: pill.shown > 0.98 ? 0 : Math.min(4, pill.fillLen / 2)

        ClippingRectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            id: track
            anchors.fill: parent
            radius: pill.r
            color: Colors.surfaceContainerHigh

            PillInk {
                width: pill.width
                height: pill.height
                glyph: pill.glyph
                name: pill.name
                value: pill.value
                ink: pill.inkOff
                valueInk: pill.muted ? Colors.outline : Colors.surfaceText
            }

            Rectangle {
                id: fill
                visible: pill.fillLen > 0
                x: 0
                y: osdRoot.vertical ? pill.height - pill.fillLen : 0
                width: osdRoot.vertical ? pill.width : pill.fillLen
                height: osdRoot.vertical ? pill.fillLen : pill.height
                color: pill.fillColor
                topLeftRadius: osdRoot.vertical ? pill.lead : 0
                topRightRadius: pill.lead
                bottomLeftRadius: 0
                bottomRightRadius: osdRoot.vertical ? 0 : pill.lead
                clip: true

                PillInk {
                    x: 0
                    y: -fill.y
                    width: pill.width
                    height: pill.height
                    glyph: pill.glyph
                    name: pill.name
                    value: pill.value
                    ink: pill.inkOn
                    valueInk: pill.inkOn
                }
            }
        }
    }
}
