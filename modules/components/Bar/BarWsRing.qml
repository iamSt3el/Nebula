import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

BarWsFace {
    id: ring

    cells: false
    hug: ring.side
    readonly property real side: 30 * ring.k
    readonly property real space: ring.track.count > 6 ? 11 : 14
    readonly property int activeId: ring.owner ? ring.owner.activeWsId : -1
    readonly property int entriesVersion: ServiceApps.list.length
    readonly property string app: {
        const tops = ring.track.present ? ring.track.slot(ring.track.activeIndex).windows : []
        const tally = {}
        let best = ""
        for (let i = 0; i < tops.length; i++) {
            const id = ServiceApps.toplevelAppId(tops[i]?.wayland)
            if (!id)
                continue
            tally[id] = (tally[id] ?? 0) + 1
            if (!best || tally[id] > tally[best])
                best = id
        }
        return best && ring.entriesVersion >= 0 ? DesktopEntries.heuristicLookup(best)?.name ?? best : ""
    }

    property string said: ""
    property real room: ring.turned || ring.app === "" ? 0 : Math.min(110 * ring.k, metrics.advanceWidth + 2) + 19 * ring.k
    Behavior on room {
        enabled: ring.track.seen
        SpatialAnim {}
    }
    length: ring.side + Math.max(0, ring.room)

    Component.onCompleted: {
        ring.said = ring.app
        caption.opacity = 1
    }
    onAppChanged: swap.restart()

    SequentialAnimation {
        id: swap
        EffectsAnim { target: caption; property: "opacity"; to: 0; speed: "fast" }
        ScriptAction { script: ring.said = ring.app }
        EffectsAnim { target: caption; property: "opacity"; to: 1 }
    }

    TextMetrics {
        id: metrics
        font: caption.font
        text: ring.app
    }

    Repeater {
        model: ring.track.count
        delegate: Shape {
            id: arc
            required property int index
            readonly property var slot: ring.track.slot(arc.index)
            readonly property real span: 360 / Math.max(1, ring.track.count)
            readonly property color empty: ring.track.mix(Qt.alpha(Colors.outline, 0.42), Colors.surfaceVariantText,
                                                          Math.max(arc.slot.occ, 0.5 * arc.slot.hov))
            width: ring.side
            height: ring.side
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                strokeWidth: (3.5 + 2 * arc.slot.lit) * ring.k
                strokeColor: ring.track.mix(ring.track.mix(arc.slot.onOther ? ring.track.far : arc.empty, Colors.error, arc.slot.alarm),
                                            Colors.primary, arc.slot.lit)

                PathAngleArc {
                    centerX: ring.side / 2
                    centerY: ring.side / 2
                    radiusX: 12 * ring.k
                    radiusY: 12 * ring.k
                    startAngle: -90 + arc.index * arc.span + ring.space / 2
                    sweepAngle: arc.span - ring.space
                }
            }
        }
    }

    BarWsNum {
        face: ring
        mid: ring.side / 2
        size: 12
        text: ring.activeId > 0 ? ring.activeId : ""
    }

    MouseArea {
        id: area
        width: ring.side
        height: ring.side
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function pick(x, y) {
            const deg = (Math.atan2(y - area.height / 2, x - area.width / 2) * 180 / Math.PI + 450) % 360
            return Math.min(ring.track.count - 1, Math.floor(deg / (360 / Math.max(1, ring.track.count))))
        }

        onPositionChanged: mouse => ring.track.hover = area.pick(mouse.x, mouse.y)
        onExited: ring.track.hover = -1
        onClicked: mouse => ring.track.go(ring.track.slot(area.pick(mouse.x, mouse.y)))
    }

    Item {
        x: ring.side + 8 * ring.k
        width: Math.max(0, ring.length - 9 * ring.k - x)
        height: ring.cross
        clip: true
        visible: !ring.turned && width > 0.5

        CustomText {
            id: caption
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 110 * ring.k)
            content: ring.said
            size: Math.round(12 * ring.k)
            weight: 500
            customColor: Colors.surfaceVariantText
            elide: Text.ElideRight
        }
    }
}
