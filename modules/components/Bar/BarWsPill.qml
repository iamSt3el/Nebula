import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

BarWsFace {
    id: pill

    readonly property bool numbers: !!pill.owner && pill.owner.wsNumbers
    readonly property int entriesVersion: ServiceApps.list.length
    readonly property bool other: !!pill.owner && pill.owner.showOtherIndicator
    property real otherT: pill.other ? 1 : 0
    Behavior on otherT { SpatialAnim { speed: "fast" } }

    gap: 4 * pill.k
    hug: 28 * pill.k
    tailRoom: 1 - pill.track.clamp01(pill.otherT)
    cellW: i => {
        const s = pill.track.slot(i)
        const used = Math.max(28, pill.numbers ? 28 : s.iconT * 20 + s.moreT * 16 + 10)
        const w = 16 + (used - 16) * s.occ
        return (w + (Math.max(w, 28) - w) * s.act) * pill.k
    }
    length: pill.lay.len + (pill.gap + 28 * pill.k) * pill.otherT

    function iconOf(appId) {
        return pill.entriesVersion < 0 ? "" : IconUtil.themeIcon(DesktopEntries.heuristicLookup(appId)?.icon, "image-missing")
    }

    Repeater {
        model: pill.track.count
        delegate: Item {
            id: back
            required property int index
            readonly property var slot: pill.track.slot(back.index)

            BarWsPart {
                face: pill
                mid: pill.mid(back.index)
                len: pill.wide(back.index)
                thick: 28 * pill.k
                color: pill.track.mix(pill.track.mix(Colors.surfaceContainerHighest, Colors.outline, 0.2 * back.slot.hov),
                                      Colors.error, back.slot.alarm)
                opacity: back.slot.occ * pill.track.clamp01(back.slot.vis)
            }

            BarWsPart {
                face: pill
                mid: pill.mid(back.index)
                len: 5 * pill.k
                thick: 5 * pill.k
                color: back.slot.dotTone
                opacity: (1 - back.slot.occ) * (1 - pill.track.near(back.index)) * pill.track.clamp01(back.slot.vis)
            }
        }
    }

    BarWsPart {
        face: pill
        mid: pill.markC
        len: pill.markW
        thick: 28 * pill.k
        color: Colors.primary
        opacity: pill.track.presence
    }

    Repeater {
        model: pill.track.count
        delegate: Item {
            id: cell
            required property int index
            readonly property var slot: pill.track.slot(cell.index)
            readonly property real near: pill.track.near(cell.index)
            readonly property real span: (cell.slot.iconT * 20 + cell.slot.moreT * 16) * pill.k
            readonly property real start: pill.mid(cell.index) - cell.span / 2 + 10 * pill.k
            opacity: pill.track.clamp01(cell.slot.vis)

            Repeater {
                model: pill.numbers ? 0 : cell.slot.icons
                delegate: IconImage {
                    id: icon
                    required property int index
                    readonly property real mid: cell.start + icon.index * 20 * pill.k
                    implicitSize: Math.round(16 * pill.k)
                    x: Math.round((pill.turned ? pill.cross / 2 : icon.mid) - width / 2)
                    y: Math.round((pill.turned ? icon.mid : pill.cross / 2) - height / 2)
                    source: pill.iconOf(ServiceApps.toplevelAppId(cell.slot.windows[icon.index]?.wayland))
                    NumberAnimation on opacity { from: 0; to: 1; duration: 200 }
                }
            }

            BarWsNum {
                face: pill
                mid: cell.start + (cell.slot.icons * 20 - 2) * pill.k
                size: 11
                text: "+" + Math.max(1, cell.slot.count - 3)
                color: cell.near > 0.5 ? Colors.primaryText : cell.slot.alarm > 0.5 ? Colors.errorText : Colors.surfaceVariantText
                opacity: pill.numbers ? 0 : pill.track.clamp01(cell.slot.moreT)
            }

            BarWsNum {
                face: pill
                mid: pill.mid(cell.index)
                size: 13
                text: cell.index + 1
                strong: cell.near > 0.5
                color: cell.near > 0.5 ? Colors.primaryText : cell.slot.alarm > 0.5 ? Colors.errorText : Colors.surfaceText
                opacity: pill.numbers ? Math.max(cell.slot.occ, pill.track.clamp01(cell.near * 2 - 1))
                                      : pill.track.clamp01(cell.near * 2 - 1) * (1 - cell.slot.occ)
            }
        }
    }

    Item {
        id: tv
        readonly property bool focused: !!pill.owner && pill.owner.otherFocused
        readonly property int count: pill.owner ? pill.owner.otherOccupied : 0
        readonly property real mid: pill.lay.len + pill.gap + 14 * pill.k
        visible: pill.otherT > 0.01
        opacity: pill.track.clamp01(pill.otherT)
        width: 28 * pill.k
        height: 28 * pill.k
        x: pill.turned ? (pill.cross - width) / 2 : tv.mid - width / 2
        y: pill.turned ? tv.mid - height / 2 : (pill.cross - height) / 2

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: tv.focused ? Colors.primary : Qt.alpha(Colors.primary, 0)
            border.width: tv.focused ? 0 : 1
            border.color: Qt.alpha(Colors.outline, 0.35)
            Behavior on color { EffectsColorAnim {} }
        }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "tv_displays"
            iconSize: 12 * pill.k
            customColor: tv.focused ? Colors.primaryText : Colors.outline
        }

        MouseArea {
            id: tvHover
            anchors.fill: parent
            hoverEnabled: true
        }

        CustomToolTip {
            content: tv.count + " workspace" + (tv.count !== 1 ? "s" : "") + " on other monitor" + (tv.focused ? " — focused" : "")
            visible: tvHover.containsMouse
        }
    }
}
