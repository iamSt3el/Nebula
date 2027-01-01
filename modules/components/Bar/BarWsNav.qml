import Quickshell
import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

BarWsFace {
    id: nav

    readonly property real barH: nav.owner && nav.owner.host && nav.owner.host.barH > 0 ? nav.owner.host.barH : 40
    readonly property bool tall: !nav.turned && nav.barH >= 56
    readonly property real pillH: nav.tall ? 32 : Math.max(24, Math.min(34, nav.barH - 10))
    readonly property real iconPx: Math.round(nav.tall ? 20 : Math.min(20, nav.pillH - 10))
    readonly property int entriesVersion: ServiceApps.list.length

    cells: false
    hug: nav.tall ? 0 : nav.pillH
    cross: nav.tall ? nav.pillH + 19 : nav.pillH
    gap: 4 * nav.k
    cellW: i => {
        const c = nav.infos[i] ?? { labelW: 0 }
        if (nav.turned)
            return nav.pillH
        if (nav.tall)
            return Math.max(64, c.labelW + 8)
        return 20 + nav.iconPx + (c.labelW + nav.lead(i)) * nav.track.slot(i).act
    }

    function lead(i) {
        return nav.track.slot(i).count > 1 ? 12 : 8
    }

    function entryOf(appId) {
        return appId !== "" && nav.entriesVersion >= 0 ? DesktopEntries.heuristicLookup(appId) : null
    }

    FontMetrics {
        id: metrics
        font.family: Appearance.fontFamily
        font.pixelSize: Math.round((nav.tall ? 11 : 12) * Appearance.fontScale)
        font.weight: 700
    }

    readonly property var infos: {
        const out = []
        const face = metrics.font.family + metrics.font.pixelSize
        for (let i = 0; i < nav.track.count; i++) {
            const tops = nav.track.slot(i).windows
            let best = null
            for (let j = 0; j < tops.length; j++) {
                if (!best || tops[j]?.activated)
                    best = tops[j]
            }
            const appId = ServiceApps.toplevelAppId(best?.wayland)
            const entry = nav.entryOf(appId)
            const label = entry?.name ?? (appId !== "" ? appId : "Empty")
            out.push({
                label: label,
                title: best?.title ?? "",
                icon: entry?.icon ? IconUtil.themeIcon(entry.icon, "") : "",
                labelW: face !== "" ? Math.min(120, Math.ceil(metrics.advanceWidth(label)) + 1) : 0
            })
        }
        return out
    }

    BarWsPart {
        readonly property real long: nav.tall ? 56 : nav.markW
        face: nav
        mid: nav.markC
        len: long
        thick: nav.pillH
        off: nav.tall ? (nav.pillH - nav.cross) / 2 : 0
        color: Colors.secondaryContainer
        opacity: nav.track.presence
    }

    Repeater {
        model: nav.track.count

        delegate: Item {
            id: cell
            required property int index
            readonly property var slot: nav.track.slot(cell.index)
            readonly property var info: nav.infos[cell.index] ?? ({ label: "", title: "", icon: "", labelW: 0 })
            readonly property real wide: nav.wide(cell.index)
            readonly property real reveal: nav.tall || nav.turned ? 0 : cell.slot.act

            x: nav.turned ? 0 : nav.mid(cell.index) - cell.wide / 2
            y: nav.turned ? nav.mid(cell.index) - cell.wide / 2 : 0
            width: nav.turned ? nav.cross : cell.wide
            height: nav.turned ? cell.wide : nav.cross
            opacity: nav.track.clamp01(cell.slot.vis)
            visible: cell.wide > 0.5
            clip: cell.slot.vis < 0.999

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: nav.turned ? nav.pillH : nav.tall ? 56 : parent.width
                height: nav.pillH
                radius: height / 2
                color: Colors.surfaceText
                opacity: 0.12 * cell.slot.hov * (1 - cell.slot.lit)
                visible: opacity > 0.004
            }

            Item {
                id: glyph
                x: nav.tall || nav.turned ? (parent.width - width) / 2 : 10
                y: (nav.pillH - height) / 2
                width: nav.iconPx
                height: nav.iconPx

                Image {
                    anchors.fill: parent
                    visible: cell.info.icon !== ""
                    source: cell.info.icon
                    sourceSize.width: 64
                    sourceSize.height: 64
                    smooth: true
                    mipmap: true
                    fillMode: Image.PreserveAspectFit
                }

                CustomText {
                    anchors.centerIn: parent
                    visible: cell.info.icon === ""
                    content: cell.index + 1
                    size: Math.round(nav.iconPx * 0.72)
                    weight: 800
                }

                Rectangle {
                    id: badge
                    visible: opacity > 0.004
                    opacity: cell.slot.count > 1 || cell.slot.urgent ? 1 : 0
                    x: parent.width - 7
                    y: parent.height - 8
                    width: Math.max(13, tally.implicitWidth + 6)
                    height: 13
                    radius: height / 2
                    color: nav.track.mix(Colors.secondary, Colors.error, cell.slot.alarm)
                    border.width: 1
                    border.color: cell.slot.lit > 0.5 ? Colors.secondaryContainer : Colors.surface
                    Behavior on opacity { EffectsAnim { speed: "fast" } }

                    Text {
                        id: tally
                        anchors.centerIn: parent
                        text: cell.slot.count > 9 ? "9+" : cell.slot.count
                        font.family: Appearance.fontFamily
                        font.pixelSize: 9
                        font.weight: 700
                        renderType: Text.NativeRendering
                        color: cell.slot.alarm > 0.5 ? Colors.errorText : Colors.secondaryText
                    }
                }
            }

            CustomText {
                visible: !nav.tall && !nav.turned && cell.reveal > 0.01
                x: glyph.x + glyph.width + nav.lead(cell.index)
                y: (nav.pillH - height) / 2
                width: Math.max(0, cell.info.labelW * cell.reveal)
                clip: true
                opacity: nav.track.clamp01(cell.reveal * 2 - 1)
                content: cell.info.label
                size: 12
                weight: 700
                elide: cell.info.labelW >= 120 && cell.reveal > 0.99 ? Text.ElideRight : Text.ElideNone
            }

            CustomText {
                visible: nav.tall
                anchors.horizontalCenter: parent.horizontalCenter
                y: nav.pillH + 4
                width: Math.min(cell.info.labelW, parent.width)
                horizontalAlignment: Text.AlignHCenter
                content: cell.info.label
                size: 11
                weight: cell.slot.active ? 700 : 500
                elide: Text.ElideRight
                customColor: cell.slot.active ? Colors.surfaceText : Colors.surfaceVariantText
            }

            MouseArea {
                id: area
                anchors.fill: parent
                enabled: cell.slot.vis > 0.5
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: {
                    if (area.containsMouse)
                        nav.track.hover = cell.index
                    else if (nav.track.hover === cell.index)
                        nav.track.hover = -1
                }
                onClicked: nav.track.go(cell.slot)
            }

            CustomToolTip {
                content: cell.info.title !== "" ? cell.info.title : "Workspace " + (cell.index + 1)
                visible: area.containsMouse && !cell.slot.active
            }
        }
    }
}
