import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: nav

    property Item owner: null
    readonly property var ids: nav.owner ? nav.owner.wsIds : []
    readonly property int activeId: nav.owner ? nav.owner.activeWsId : -1
    readonly property real k: nav.owner ? nav.owner.k : 1
    readonly property real barH: nav.owner && nav.owner.host && nav.owner.host.barH > 0 ? nav.owner.host.barH : 40
    readonly property bool tall: nav.barH >= 56
    readonly property real pillH: nav.tall ? 32 : Math.max(24, Math.min(34, nav.barH - 10))
    readonly property real iconPx: Math.round(nav.tall ? 20 : Math.min(20, nav.pillH - 10))
    readonly property int entriesVersion: ServiceApps.list.length

    readonly property var apps: {
        const out = ({})
        const tops = Hyprland.toplevels?.values ?? []
        for (let i = 0; i < tops.length; i++) {
            const t = tops[i]
            const ws = t?.workspace?.id ?? -1
            if (ws < 1)
                continue
            const id = t?.wayland?.appId ?? ""
            if (!out[ws] || t.activated)
                out[ws] = { appId: id, title: t?.title ?? "" }
        }
        return out
    }

    implicitWidth: row.implicitWidth
    implicitHeight: nav.tall ? nav.pillH + 4 + 15 : nav.pillH

    function entryOf(appId) {
        return appId !== "" && nav.entriesVersion >= 0 ? DesktopEntries.heuristicLookup(appId) : null
    }

    Row {
        id: row
        anchors.centerIn: parent

        Repeater {
            model: nav.ids

            delegate: Item {
                id: cell
                required property int modelData
                required property int index

                readonly property var ws: ServiceWorkspaces.getWorkspace(cell.modelData)
                readonly property bool onOther: !!nav.owner && nav.owner.perMonitorMode && !!cell.ws && !!cell.ws.monitor
                    && cell.ws.monitor.name !== nav.owner.screenName
                readonly property bool active: cell.modelData === nav.activeId
                readonly property bool shown: cell.active || (!!cell.ws && !cell.onOther)
                readonly property var app: nav.apps[cell.modelData] ?? null
                readonly property var entry: cell.app ? nav.entryOf(cell.app.appId) : null
                readonly property string name: cell.entry?.name ?? (cell.app ? cell.app.appId : "")
                readonly property string label: cell.name !== "" ? cell.name : "Empty"
                readonly property string iconSrc: cell.entry?.icon ? IconUtil.themeIcon(cell.entry.icon, "") : ""
                readonly property real gap: 4 * nav.k
                readonly property real labelW: Math.min(120, labelMetrics.advanceWidth + 1)
                property real reveal: nav.tall ? 0 : cell.active ? 1 : 0
                readonly property real pillW: nav.tall ? 56
                    : 10 + nav.iconPx + (cell.labelW + 8) * cell.reveal + 10
                readonly property real natural: (nav.tall ? Math.max(64, cell.labelW + 8) : cell.pillW) + cell.gap

                property real showT: cell.shown ? 1 : 0
                Behavior on showT { SpatialAnim { speed: "fast" } }
                Behavior on reveal { SpatialAnim { speed: "fast" } }

                width: cell.natural * cell.showT
                height: nav.implicitHeight
                opacity: cell.showT
                clip: cell.showT < 0.999

                TextMetrics {
                    id: labelMetrics
                    font.family: Appearance.fontFamily
                    font.pixelSize: nav.tall ? 11 : 12
                    font.weight: 700
                    text: cell.label
                }

                Rectangle {
                    id: pill
                    x: ((nav.tall ? cell.natural - cell.gap : cell.pillW) - width) / 2
                    y: 0
                    width: cell.pillW
                    height: nav.pillH
                    radius: height / 2
                    color: cell.active ? Colors.secondaryContainer
                         : hov.containsMouse ? Colors.surfaceContainerHighest : Qt.alpha(Colors.surfaceContainerHighest, 0)
                    Behavior on color { EffectsColorAnim {} }

                    Item {
                        id: glyphBox
                        x: nav.tall ? (pill.width - width) / 2 : 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: nav.iconPx
                        height: nav.iconPx

                        Image {
                            anchors.fill: parent
                            visible: cell.iconSrc !== ""
                            source: cell.iconSrc
                            sourceSize.width: 64
                            sourceSize.height: 64
                            smooth: true
                            mipmap: true
                            fillMode: Image.PreserveAspectFit
                        }

                        CustomText {
                            anchors.centerIn: parent
                            visible: cell.iconSrc === ""
                            content: cell.modelData.toString()
                            size: Math.round(nav.iconPx * 0.72)
                            weight: 800
                            customColor: cell.active ? Colors.secondaryContainerText : Colors.surfaceText
                        }
                    }

                    CustomText {
                        visible: !nav.tall && cell.reveal > 0.01
                        x: glyphBox.x + glyphBox.width + 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: cell.labelW * cell.reveal
                        clip: true
                        opacity: cell.reveal
                        content: cell.label
                        size: 12
                        weight: 700
                        elide: Text.ElideRight
                        customColor: Colors.secondaryContainerText
                    }
                }

                CustomText {
                    visible: nav.tall
                    anchors.horizontalCenter: pill.horizontalCenter
                    y: nav.pillH + 4
                    width: Math.min(cell.labelW, cell.natural - cell.gap)
                    horizontalAlignment: Text.AlignHCenter
                    content: cell.label
                    size: 11
                    weight: cell.active ? 700 : 500
                    elide: Text.ElideRight
                    customColor: cell.active ? Colors.surfaceText : Colors.surfaceVariantText
                }

                MouseArea {
                    id: hov
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (nav.owner) nav.owner.focusWs(cell.modelData, cell.ws)
                }

                CustomToolTip {
                    content: cell.app && cell.app.title !== "" ? cell.app.title : "Workspace " + cell.modelData
                    visible: hov.containsMouse && !cell.active
                }
            }
        }
    }
}
