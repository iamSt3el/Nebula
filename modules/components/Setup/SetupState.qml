import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings
import qs.modules.services

Item {
    id: root

    visible: false

    property bool installMode: false
    property bool updateMode: false

    property var upd: ({})
    property bool updReady: false
    readonly property int behind: root.upd.behind ?? 0
    readonly property bool canUpdate: root.updReady && !!root.upd.repo && root.behind > 0 && !root.upd.dirty && (root.upd.error ?? "") === ""
    readonly property var updSteps: root.upd.steps ?? []
    readonly property var sudoGroups: ["sysupdate", "base", "aur", "packages", "fonts", "plugins", "system", "login"]
    readonly property bool needsPassword: root.installMode || root.runGroups.some(g => root.sudoGroups.indexOf(g) >= 0)
    readonly property bool ready: root.updateMode ? root.probed && root.canUpdate : root.probed && root.featsReady && root.lookReady

    readonly property string shellDir: Quickshell.shellDir
    readonly property string cli: root.shellDir + "/bin/nebula"
    readonly property string home: Quickshell.env("HOME")
    readonly property string hyprDir: ServiceKeybinds.hyprDir

    property bool probed: false
    property string hyprVersion: ""
    property bool hasLua: false
    property bool confOnly: false
    property string aurHelper: ""
    property string freeSpace: ""
    property string configSize: ""
    property bool keysActive: false
    property bool hasKittyConf: false
    property bool hasStarship: false
    property bool hasGreeter: false
    property string currentDm: ""
    property bool hasLogin: false

    readonly property bool otherDm: root.currentDm !== "" && root.currentDm !== "greetd"
    readonly property string dmName: ({ sddm: "SDDM", gdm: "GDM", lightdm: "LightDM", ly: "Ly", lxdm: "LXDM" })[root.currentDm] ?? root.currentDm
    readonly property string loginDetail: !root.probed ? "Checking…"
        : root.hasLogin ? (root.login ? "On, files refreshed" : "On")
        : root.otherDm ? "Replaces " + root.dmName + " from the next boot"
        : "greetd, from the next boot"

    readonly property bool hyprOld: root.hyprVersion !== "" && root.versionLess(root.hyprVersion, "0.56")

    property bool backup: false
    property bool sysUpdate: false
    property string hyprChoice: "keep"
    property bool keys: false
    property bool keysTouched: false
    property bool kitty: root.installMode
    property bool starship: root.installMode
    property bool greeter: root.installMode
    property bool login: false

    property string wallpaper: ""
    property string startWallpaper: ""
    property string mode: "dark"
    property string startMode: "dark"
    property string scheme: "scheme-content"
    property string startScheme: "scheme-content"
    property var feats: ({})
    property bool lookReady: false
    property bool featsReady: false

    readonly property bool ownConfig: root.hasLua && root.hyprChoice === "keep"
    readonly property bool updateNeeded: root.sysUpdate || root.hyprOld
    readonly property bool lookChanged: root.wallpaper !== root.startWallpaper || root.mode !== root.startMode || root.scheme !== root.startScheme

    readonly property var hiddenFeatures: ["books"]
    readonly property var featureList: Features.list.filter(f => !f.hypr && root.hiddenFeatures.indexOf(f.id) < 0)
    readonly property int featuresOn: root.featureList.filter(f => !!root.feats[f.id]).length

    readonly property var tones: [
        { value: "scheme-neutral", label: "Calm", icon: "water_drop" },
        { value: "scheme-content", label: "Balanced", icon: "contrast" },
        { value: "scheme-vibrant", label: "Vivid", icon: "palette" }
    ]

    function versionLess(a, b) {
        const x = a.split(".").map(n => parseInt(n) || 0)
        const y = b.split(".").map(n => parseInt(n) || 0)
        for (let i = 0; i < Math.max(x.length, y.length); i++) {
            if ((x[i] ?? 0) !== (y[i] ?? 0))
                return (x[i] ?? 0) < (y[i] ?? 0)
        }
        return false
    }

    function setFeature(id, on) {
        const next = Object.assign({}, root.feats)
        next[id] = on
        root.feats = next
    }

    function setKeys(on) {
        root.keysTouched = true
        root.keys = on
    }

    function fileName(path) {
        return path.substring(path.lastIndexOf("/") + 1)
    }

    readonly property bool keysOffered: root.installMode ? root.ownConfig : (root.hasLua && !root.keysActive)

    function updatePlan() {
        const out = []
        const has = g => root.updSteps.indexOf(g) >= 0
        const pick = list => list.filter(g => has(g))
        out.push({ id: "pull", label: "Get the new version", sub: (root.upd.current ?? "") + " → " + (root.upd.latest ?? ""), groups: [], secs: 10 })
        if (pick(["base", "aur", "packages"]).length > 0)
            out.push({ id: "packages", label: "Packages", sub: "Anything new from pacman and the AUR", groups: pick(["base", "aur", "packages"]), secs: 90 })
        if (has("fonts"))
            out.push({ id: "fonts", label: "Fonts", sub: "Rubik, Titan One, Google Sans Flex", groups: ["fonts"], secs: 20 })
        if (pick(["python", "plugins"]).length > 0)
            out.push({ id: "build", label: has("plugins") ? "Rebuild plugins" : "Python", sub: pick(["python", "plugins"]).map(g => g === "python" ? "Python venv" : "WfRecorder, Nebula, video wallpapers").join(", "), groups: pick(["python", "plugins"]), secs: has("plugins") ? 90 : 30 })
        if (has("system"))
            out.push({ id: "system", label: "Command and services", sub: "nebula command, app entry, services", groups: ["system"], secs: 15 })
        if (has("hypr"))
            out.push({ id: "hypr", label: "Hyprland files", sub: "Refresh ~/.config/hypr/nebula", groups: ["hypr"], secs: 2 })
        out.push({ id: "apply", label: "Restart Nebula", sub: "Opens on the new version", groups: [], secs: 5 })
        return out
    }

    readonly property var plan: {
        if (root.updateMode)
            return root.updatePlan()
        const out = []
        if (root.installMode) {
            if (root.backup)
                out.push({ id: "backup", label: "Back up ~/.config", sub: (root.configSize !== "" ? root.configSize + " to " : "To ") + "~/nebula-backup", groups: ["backup"], secs: 40 })
            if (root.updateNeeded)
                out.push({ id: "sysupdate", label: "Update the system", sub: "pacman -Syu", groups: ["sysupdate"], secs: 120 })
            out.push({ id: "packages", label: "Install packages", sub: "pacman, the AUR and uv", groups: ["base", "aur", "packages"], secs: 180 })
            out.push({ id: "fonts", label: "Fonts", sub: "Rubik, Titan One, Google Sans Flex", groups: ["fonts"], secs: 20 })
            out.push({ id: "build", label: "Python and plugins", sub: "Nebula, WfRecorder, video wallpapers", groups: ["python", "plugins"], secs: 90 })
            out.push({ id: "system", label: "Command and services", sub: "nebula command, services, groups", groups: ["system"], secs: 15 })
            out.push({ id: "hypr", label: "Hyprland files", sub: root.ownConfig ? "nebula/ and require lines" + (root.keys ? ", with shortcuts" : "") : "Starter config, yours backed up", groups: ["hypr"], secs: 2 })
        } else if (root.keysOffered && root.keys) {
            out.push({ id: "keys", label: "Nebula shortcuts", sub: "keybinds.lua and one require line", groups: ["keys"], secs: 2 })
        }
        const term = [root.kitty ? "kitty" : "", root.starship ? "Starship" : "", root.greeter ? "greeter" : ""].filter(t => t !== "")
        if (term.length > 0)
            out.push({ id: "terminal", label: "Terminal", sub: term.join(", "), groups: ["terminal"], secs: 2 })
        if (root.login)
            out.push({ id: "login", label: "Login screen",
                       sub: root.hasLogin ? "Refresh Nebula's greeter" : root.otherDm ? "greetd, replaces " + root.dmName : "greetd with Nebula's greeter",
                       groups: ["login"], secs: 20 })
        out.push({ id: "apply", label: root.installMode ? "Colours and start" : "Look and features",
                   sub: root.wallpaper !== "" ? "Palette from " + root.fileName(root.wallpaper) : "Features and colours", groups: [], secs: 10 })
        return out
    }

    readonly property var runGroups: {
        const out = []
        for (const row of root.plan)
            for (const g of row.groups)
                out.push(g)
        return out
    }

    readonly property int planSecs: root.plan.reduce((a, r) => a + r.secs, 0)

    function runArgs() {
        if (root.updateMode)
            return ["--hypr", "keep", "--keys", root.keysActive ? "1" : "0",
                    "--kitty", "0", "--starship", "0", "--greeter", "0"]
        return ["--hypr", root.ownConfig ? "keep" : "starter",
                "--keys", root.keys ? "1" : "0",
                "--kitty", root.kitty ? "1" : "0",
                "--starship", root.starship ? "1" : "0",
                "--greeter", root.greeter ? "1" : "0"]
    }

    property var defaults: []
    property var userBinds: []
    property bool scanned: false

    readonly property var conflicts: {
        const out = []
        for (const d of root.defaults) {
            const k = ServiceKeybinds.normalize(d.key)
            const o = root.userBinds.find(e => ServiceKeybinds.normalize(e.origKey) === k && e.action !== d.action)
            if (o)
                out.push({ key: d.key, ours: d.action, yours: o.name ?? o.action ?? "" })
        }
        return out
    }

    readonly property bool keysReady: root.scanned && root.probed
    onKeysReadyChanged: {
        if (root.keysReady && !root.keysTouched)
            root.keys = root.conflicts.length === 0
    }

    onProbedChanged: {
        if (!root.probed)
            return
        if (!root.hasLua)
            root.hyprChoice = "starter"
        root.login = root.installMode && !root.otherDm
        if (!root.installMode) {
            root.kitty = false
            root.starship = false
            root.greeter = false
        }
    }

    function initLook(text) {
        let c = {}
        try {
            c = JSON.parse(text)
        } catch (e) {
            c = {}
        }
        const t = SettingsConfig.theme ?? {}
        root.wallpaper = c.sourceWallpaper ?? c.wallpaper ?? ""
        root.startWallpaper = root.wallpaper
        root.mode = (t.matugenTheme ?? "dark").toLowerCase()
        root.startMode = root.mode
        root.scheme = t.matugenScheme ?? "scheme-content"
        root.startScheme = root.scheme
        root.lookReady = true
    }

    function initFeatures() {
        if (root.featsReady || !SettingsConfig.settingsReady)
            return
        const fresh = root.installMode && Object.keys(SettingsConfig.features ?? {}).length === 0
        const out = {}
        for (const f of root.featureList)
            out[f.id] = fresh ? f.fresh : Features.on(f.id)
        root.feats = out
        root.featsReady = true
    }

    Connections {
        target: SettingsConfig
        function onSettingsReadyChanged() {
            root.initFeatures()
            if (SettingsConfig.settingsReady)
                colorsFile.reload()
        }
    }

    Component.onCompleted: root.initFeatures()

    FileView {
        id: colorsFile
        path: root.home + "/.cache/quickshell/colors.json"
        onLoaded: if (SettingsConfig.settingsReady) root.initLook(colorsFile.text())
        onLoadFailed: if (SettingsConfig.settingsReady) root.initLook("")
    }

    Process {
        running: true
        command: ["sh", "-c", [
            'h="${XDG_CONFIG_HOME:-$HOME/.config}"',
            'command -v Hyprland >/dev/null && echo "hypr=$(Hyprland --version 2>/dev/null | sed -n "s/^Hyprland \\([0-9][0-9.]*\\).*/\\1/p" | head -n1)"',
            '[ -f "$h/hypr/hyprland.lua" ] && echo lua=1',
            '[ -f "$h/hypr/hyprland.conf" ] && [ ! -f "$h/hypr/hyprland.lua" ] && echo conf=1',
            'for a in yay paru; do command -v $a >/dev/null && { echo aur=$a; break; }; done',
            'echo "free=$(df -h --output=avail "$HOME" 2>/dev/null | tail -n1 | tr -d " ")"',
            '[ -f "$h/kitty/kitty.conf" ] && echo kitty=1',
            '[ -f "$h/starship.toml" ] && echo star=1',
            'grep -qs nebula-fetch "$HOME/.bashrc" "$HOME/.zshrc" && echo greet=1',
            'dm=/etc/systemd/system/display-manager.service; [ -e "$dm" ] && echo "dm=$(basename "$(readlink -f "$dm")" .service)"',
            'grep -qs nebula-sway /etc/greetd/config.toml && echo login=1',
            '"$1" hypr status "$h/hypr/nebula/keybinds.lua" 2>/dev/null | grep -q \'"required": true\' && echo keys=1',
            'exit 0'].join("\n"), "sh", root.cli]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {}
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i > 0)
                        v[line.slice(0, i)] = line.slice(i + 1)
                }
                root.hyprVersion = v.hypr ?? ""
                root.hasLua = v.lua === "1"
                root.confOnly = v.conf === "1"
                root.aurHelper = v.aur ?? ""
                root.freeSpace = v.free ?? ""
                root.hasKittyConf = v.kitty === "1"
                root.hasStarship = v.star === "1"
                root.hasGreeter = v.greet === "1"
                root.currentDm = v.dm ?? ""
                root.hasLogin = v.login === "1"
                root.keysActive = v.keys === "1"
                root.probed = true
            }
        }
    }

    function checkUpdate() {
        root.updReady = false
        updProc.running = true
    }

    Process {
        id: updProc
        running: root.updateMode
        command: [root.cli, "update", "check", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.upd = JSON.parse(text)
                } catch (e) {
                    root.upd = ({ error: "Could not read the update check." })
                }
                root.updReady = true
            }
        }
    }

    Process {
        running: root.installMode
        command: ["du", "-sh", root.home + "/.config"]
        stdout: StdioCollector {
            onStreamFinished: root.configSize = text.trim().split(/\s+/)[0] ?? ""
        }
    }

    FileView {
        id: repoKeys
        path: root.shellDir + "/config/hypr/nebula/keybinds.lua"
        onLoaded: {
            const out = []
            const re = /hl\.bind\(\s*mod\s*\.\.\s*"\s*\+\s*([^"]+)"\s*,\s*hl\.dsp\.global\("quickshell:(\w+)"\)/g
            let m
            const text = repoKeys.text()
            while ((m = re.exec(text)) !== null)
                out.push({ key: "SUPER + " + m[1].trim(), action: m[2] })
            root.defaults = out
        }
    }

    Process {
        running: true
        command: ["sh", "-c", 'find -L "$1" -name "*.lua" ! -path "$1/nebula/keybinds.lua" -exec sh -c \'for f; do printf "\\n@@FILE %s\\n" "$f"; cat "$f"; done\' sh {} + 2>/dev/null',
                  "sh", root.hyprDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const chunk of text.split("\n@@FILE ").slice(1)) {
                    const nl = chunk.indexOf("\n")
                    for (const e of ServiceKeybinds.parse(chunk.slice(nl + 1), "scan"))
                        out.push(e)
                }
                root.userBinds = out
                root.scanned = true
            }
        }
    }
}
