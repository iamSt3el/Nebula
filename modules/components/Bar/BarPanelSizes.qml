import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import Qt5Compat.GraphicalEffects as GE
import QtQuick.Shapes
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

QtObject {
    id: sizes

    required property Item block
    readonly property bool weatherBare: ServiceWeather.currentCondition === null && !GlobalStates.barEditMode

    function widthOf(k) {
        switch (k) {
        case "weather":   return Math.min(sizes.weatherBare ? Math.min(360, BarLayout.panelW("weather")) : BarLayout.panelW("weather"), sizes.block.widthRoom)
        case "calendar":  return BarLayout.panelW("calendar")
        case "musicPoster": return 480
        case "musicDial": return 380
        case "musicSources": return 440
        case "musicBeads": return 540
        case "musicDevelop": return 460
        case "musicShape": return 440
        case "tray":      return sizes.block.itemOf("tray") ? sizes.block.itemOf("tray").implicitWidth
                                                              : 28 + sizes.block.trayCols * 36 + (sizes.block.trayCols - 1) * 6
        case "trayMenu":  return 260
        case "sound":     return 360
        case "soundscape": return 360
        case "network":   return 380
        case "bluetooth": return 380
        case "brightness": return 340
        case "powerMode": return 320
        case "battery":   return 400
        case "claudeCode": return 400
        case "cpu":       return 380
        case "memory":    return 380
        case "wiz":       return 380
        case "dashboard": return sizes.block.itemOf("dashboard")?.inPage ? Math.min(sizes.block.itemOf("dashboard").pageW, sizes.block.widthRoom)
                                 : Math.min(BarLayout.panelW("dashboard"), sizes.block.widthRoom)
        case "phoneStatus": return 400
        case "phoneNotifs": return 420
        case "phoneCall": return 400
        case "power":     return 360
        case "windowInfo": return 360
        case "wsDial":    return 360
        case "more":      return sizes.block.itemOf("more") ? sizes.block.itemOf("more").implicitWidth : 240
        case "notifications": return 400
        case "dockPreview": return sizes.block.dockPreviewWidth
        case "dockMenu":  return 210
        case "clipboard": return Math.min(460, sizes.block.widthRoom)
        case "wallpaper": return Math.min(ServiceWallpaper.panelWidth, sizes.block.widthRoom)
        case "osd": {
            const n = Math.max(1, GlobalStates.osdKinds.length)
            return sizes.block.vertical ? 16 + n * 48 + (n - 1) * 8 : 16 + n * (n > 1 ? 220 : 284) + (n - 1) * 8
        }
        case "launcher":  return BarLayout.panelW("launcher")
        }
        return 0
    }

    function heightOf(k) {
        switch (k) {
        case "weather":   return sizes.weatherBare ? Math.min(sizes.block.itemOf("weather") ? sizes.block.itemOf("weather").implicitHeight : 292, sizes.block.heightRoom)
                                                   : BarLayout.panelHeightIn("weather",
                                                         sizes.block.itemOf("weather") ? sizes.block.itemOf("weather").implicitHeight : Appearance.size.weatherPanelHeight,
                                                         sizes.heightCap("weather"))
        case "calendar":  return BarLayout.panelHeightIn("calendar", Appearance.size.calanderHeight, sizes.block.heightRoom)
        case "musicPoster": return 300
        case "musicDial": return 410
        case "musicSources": return 340
        case "musicBeads": return 190
        case "musicDevelop": return 230
        case "musicShape": return 240
        case "tray":      return sizes.block.itemOf("tray") ? sizes.block.itemOf("tray").implicitHeight
                                                              : 28 + sizes.block.trayRows * 36 + (sizes.block.trayRows - 1) * 6
        case "trayMenu":  return sizes.block.itemOf("trayMenu") ? sizes.block.itemOf("trayMenu").implicitHeight : 160
        case "sound":     return sizes.block.itemOf("sound") ? sizes.block.itemOf("sound").implicitHeight : 420
        case "soundscape": return sizes.block.itemOf("soundscape") ? sizes.block.itemOf("soundscape").implicitHeight : 560
        case "network":   return 600
        case "bluetooth": return 600
        case "brightness": return sizes.block.itemOf("brightness") ? sizes.block.itemOf("brightness").implicitHeight : 150
        case "powerMode": return sizes.block.itemOf("powerMode") ? sizes.block.itemOf("powerMode").implicitHeight + 28 : 316
        case "power":     return sizes.block.itemOf("power") ? sizes.block.itemOf("power").implicitHeight : 460
        case "windowInfo": return sizes.block.itemOf("windowInfo") ? sizes.block.itemOf("windowInfo").implicitHeight : 300
        case "wsDial":    return sizes.block.itemOf("wsDial") ? sizes.block.itemOf("wsDial").implicitHeight : 500
        case "more":      return sizes.block.itemOf("more") ? sizes.block.itemOf("more").implicitHeight : 120
        case "notifications": return sizes.block.measured("notifications", 120)
        case "battery":   return sizes.block.itemOf("battery") ? sizes.block.itemOf("battery").implicitHeight : 520
        case "claudeCode": return sizes.block.itemOf("claudeCode") ? sizes.block.itemOf("claudeCode").implicitHeight : 480
        case "cpu":       return sizes.block.itemOf("cpu") ? sizes.block.itemOf("cpu").implicitHeight : 600
        case "memory":    return sizes.block.itemOf("memory") ? sizes.block.itemOf("memory").implicitHeight : 600
        case "wiz":       return sizes.block.itemOf("wiz") ? sizes.block.itemOf("wiz").implicitHeight : 640
        case "dashboard": return sizes.block.itemOf("dashboard")?.inPage ? Math.min(sizes.block.itemOf("dashboard").pageH, sizes.heightCap("dashboard"))
                                 : BarLayout.panelHeightIn("dashboard",
                                                           sizes.block.itemOf("dashboard") ? sizes.block.itemOf("dashboard").implicitHeight
                                                               : GlobalStates.dashboardHeight > 0 ? GlobalStates.dashboardHeight : 600,
                                                           sizes.heightCap("dashboard"))
        case "phoneStatus": return sizes.block.itemOf("phoneStatus") ? sizes.block.itemOf("phoneStatus").implicitHeight : 260
        case "phoneNotifs": return sizes.block.itemOf("phoneNotifs") ? sizes.block.itemOf("phoneNotifs").implicitHeight : 300
        case "phoneCall": return sizes.block.itemOf("phoneCall") ? sizes.block.itemOf("phoneCall").implicitHeight : 300
        case "dockPreview": return sizes.block.itemOf("dockPreview") ? sizes.block.itemOf("dockPreview").implicitHeight : 90
        case "dockMenu":  return sizes.block.itemOf("dockMenu") ? sizes.block.itemOf("dockMenu").implicitHeight : 150
        case "clipboard": return Math.min(sizes.block.itemOf("clipboard") ? sizes.block.itemOf("clipboard").implicitHeight : 660, sizes.heightCap("clipboard"))
        case "wallpaper": return ServiceWallpaper.panelHeight
        case "osd":       return sizes.block.vertical ? 330 : 64
        case "launcher":  return Math.max(320, Math.min(BarLayout.panelH("launcher"), sizes.block.heightRoom))
        }
        return 0
    }

    function heightCap(k) {
        const it = sizes.block.itemOf(k)
        return it && it.maxContentH !== undefined ? Math.min(sizes.block.heightRoom, it.maxContentH) : sizes.block.heightRoom
    }
}
