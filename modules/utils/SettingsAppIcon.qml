pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings

Singleton {
    id: root

    readonly property string template: Quickshell.shellDir + "/assets/applications/nebula-settings.svg"
    readonly property string installed: Paths.home + "/.local/share/icons/hicolor/scalable/apps/nebula-settings.svg"
    readonly property string plate: String(Colors.primaryFixedVariantText).toLowerCase()
    readonly property string gear: String(Colors.primaryFixedDim).toLowerCase()
    readonly property string moon: String(Colors.tertiaryFixedDim).toLowerCase()
    readonly property string key: (root.plate + root.gear + root.moon).replace(/#/g, "")
    readonly property bool coloured: Colors.currentTheme !== WallpaperTheme || WallpaperTheme.primed
    readonly property bool usable: root.coloured && /^[0-9a-f]{18}$/.test(root.key)
    readonly property bool ready: root.path !== root.template

    property string path: root.template
    property string pending: ""
    property bool hasInstalled: false
    property string installedKey: ""

    onKeyChanged: Qt.callLater(root.write)
    onUsableChanged: Qt.callLater(root.write)

    function svg() {
        const t = tpl.text()
        if (t.indexOf("<svg") < 0)
            return ""
        const tones = { "#205026": root.plate, "#9ed49d": root.gear, "#a1ced5": root.moon }
        return t.replace(/#205026|#9ed49d|#a1ced5/gi, m => tones[m.toLowerCase()])
    }

    function write() {
        if (!root.usable || !tpl.loaded)
            return
        const s = root.svg()
        if (s === "")
            return
        if (root.hasInstalled && root.installedKey !== root.key) {
            root.installedKey = root.key
            inst.setText(s)
        }
        const target = Paths.cache("nebula-settings-" + root.key + ".svg")
        if (target === root.path || target === root.pending)
            return
        root.pending = target
        out.path = target
        out.setText(s)
    }

    FileView {
        id: tpl
        path: root.template
        printErrors: false
        onLoaded: Qt.callLater(root.write)
    }

    FileView {
        id: out
        preload: false
        atomicWrites: true
        printErrors: false
        onSaved: {
            if (out.path !== root.pending)
                return
            const old = root.path
            root.path = out.path
            root.pending = ""
            if (old !== root.template && old !== root.path)
                Quickshell.execDetached(["rm", "-f", old])
        }
        onSaveFailed: root.pending = ""
    }

    FileView {
        id: inst
        path: root.installed
        printErrors: false
        onLoaded: {
            root.hasInstalled = true
            Qt.callLater(root.write)
        }
    }
}
