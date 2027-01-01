import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

QtObject {
    id: slot

    required property int index
    property int wsId: slot.index + 1
    property Item track: null
    readonly property Item owner: slot.track ? slot.track.owner : null

    readonly property var ws: slot.wsId > 0 ? ServiceWorkspaces.getWorkspace(slot.wsId) : null
    readonly property bool onOther: !!slot.owner && slot.owner.perMonitorMode && !!slot.ws && !!slot.ws.monitor
        && slot.ws.monitor.name !== slot.owner.screenName
    readonly property var windows: slot.ws && !slot.onOther && slot.ws.toplevels ? slot.ws.toplevels.values : []
    readonly property int count: slot.windows.length
    readonly property int icons: Math.min(3, slot.count)
    readonly property bool active: !!slot.track && slot.wsId > 0 && slot.track.activeIndex === slot.index
    readonly property bool occupied: !!slot.ws && !slot.onOther
        && (slot.count > 0 || (!slot.active && !(SettingsConfig.general.persistentWorkspaces ?? false)))
    readonly property bool urgent: slot.occupied && !slot.active && slot.ws.urgent === true
    readonly property bool shown: !slot.track || !slot.track.hideEmpty || slot.occupied || slot.active

    property real act: slot.active ? 1 : 0
    property real occ: slot.occupied ? 1 : 0
    property real vis: slot.shown ? 1 : 0
    property real urg: slot.urgent ? 1 : 0
    property real hov: slot.track && slot.track.hover === slot.index ? 1 : 0
    property real iconT: slot.icons
    property real moreT: slot.count > 3 ? 1 : 0

    Behavior on act { SpatialAnim { speed: "fast" } }
    Behavior on occ { EffectsAnim {} }
    Behavior on vis { SpatialAnim { speed: "fast" } }
    Behavior on urg { EffectsAnim {} }
    Behavior on hov { EffectsAnim { speed: "fast" } }
    Behavior on iconT { SpatialAnim { speed: "fast" } }
    Behavior on moreT { SpatialAnim { speed: "fast" } }

    readonly property real lit: Math.max(0, Math.min(1, slot.act))
    readonly property real alarm: slot.urg > 0 && slot.track ? slot.urg * (0.45 + 0.55 * slot.track.pulse) : 0
    readonly property color dotTone: slot.tone(slot.track ? slot.track.soft : "transparent")
    readonly property color numTone: slot.tone(slot.track ? slot.track.ink : "transparent")

    function tone(used) {
        const t = slot.track
        if (!t)
            return "transparent"
        const base = slot.onOther ? t.far : t.mix(t.dim, used, slot.occ)
        return slot.alarm > 0 ? t.mix(base, t.alert, slot.alarm) : base
    }
}
