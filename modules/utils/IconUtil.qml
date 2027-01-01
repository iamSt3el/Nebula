// IconUtils.qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.settings

Item {
    property var greyIndex: ({})

    FileView {
        path: KindleMode.recolorIcons && KindleMode.iconAssets !== "" ? KindleMode.iconAssets + "/icon-index.json" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                greyIndex = JSON.parse(text())
            } catch (e) {
                greyIndex = ({})
            }
        }
    }

    property var colourIndex: ({})

    PersistentProperties {
        id: iconStart
        reloadableId: "iconUtilStartTheme"
        property string theme: ""
        property bool known: false
        property bool reading: false
        onLoaded: if (!iconStart.known) iconStart.reading = true
    }

    FileView {
        path: iconStart.reading ? Paths.home + "/.config/qt6ct/qt6ct.conf" : ""
        onLoaded: {
            const m = text().match(/^icon_theme=(.*)$/m)
            iconStart.theme = m ? m[1].trim() : ""
            iconStart.known = true
            iconStart.reading = false
        }
    }

    FileView {
        path: iconStart.theme.startsWith("nebula-grey-")
            ? Paths.cache("grey-icons/assets/source-index.json") : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                colourIndex = JSON.parse(text())
            } catch (e) {
                colourIndex = ({})
            }
        }
    }

    function fileUrl(path) {
        return path.startsWith("/") ? String(Qt.resolvedUrl(path)) : path
    }

    function themeIcon(name, fallback) {
        const file = KindleMode.recolorIcons ? greyIndex[name ?? ""] : colourIndex[name ?? ""]
        if (file)
            return fileUrl(file)
        if (name === "nebula-settings")
            return fileUrl(SettingsAppIcon.path)
        return fallback === undefined ? Quickshell.iconPath(name) : Quickshell.iconPath(name, fallback)
    }

    function getIconName(windowClass) {
        const iconMap = {
            "firefox": "firefox",
            "google-chrome": "google-chrome",
            "chromium": "chromium",
            "code": "visual-studio-code",
            "discord": "discord",
            "spotify": "spotify",
            "kitty": "kitty",
            "alacritty": "Alacritty",
            "thunar": "thunar",
            "vlc": "vlc",
            "steam": "steam",
            "obsidian": "obsidian",
            "telegram": "telegram",
            "brave-browser": "brave-browser",
            "zen": "zen-browser",
            "emblem-mail": "telegram",
            "quickshell": "Quickshell"

        }

        if (!windowClass) return ""
        var lowerClass = windowClass.toLowerCase()
        return iconMap[lowerClass] || lowerClass || ""
    }

    function imageSource(src) {
        const s = src ?? ""
        return s.startsWith("image://icon//") ? s.slice(13) : s
    }

    function notifSymbol(appIcon, appName) {
        const ic = (appIcon || "").toLowerCase()
        const ap = (appName || "").toLowerCase()
        if (ic.includes("camera-photo") || ap.includes("screenshot")) return "photo_camera"
        if (ic.includes("camera-video") || ap.includes("record"))     return "screen_record"
        if (ic.includes("dialog-error") || ic.includes("error"))      return "error_outline"
        if (ic.includes("bluetooth"))                                  return "bluetooth"
        if (ic.includes("network") || ic.includes("wifi"))            return "wifi"
        if (ic.startsWith("battery_"))                                 return ic
        if (ic.includes("battery"))                                    return "battery_std"
        if (ic.includes("volume") || ic.includes("audio"))            return "volume_up"
        return ""
    }

    function getIconPath(windowClass, fallback = "application-x-executable") {
        return themeIcon(getIconName(windowClass), fallback)
    }

    function getDesktopIconPath(iconName, fallback = "application-x-executable") {
        const icon = iconName ?? ""
        if (icon.startsWith("file://") || icon.startsWith("/"))
            return icon
        return themeIcon(icon, fallback)
    }

    function getSystemIcon(iconName) {
        if (KindleMode.recolorIcons && KindleMode.iconAssets !== "")
            return KindleMode.iconAssets + "/" + iconName + ".svg"
        return Quickshell.shellPath("assets/" + iconName + ".svg")
    }

    function getSystemIconPng(iconName){
        return Quickshell.shellPath("assets/" + iconName + ".png")
    }

    function getImage(name){
        return Quickshell.shellPath("assets/" + name)
    }
}

