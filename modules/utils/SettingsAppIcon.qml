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
    readonly property string fill: String(Colors.primary).toLowerCase()
    readonly property string core: String(Colors.tertiary).toLowerCase()
    readonly property string key: (root.fill + root.core).replace(/#/g, "")
    readonly property bool usable: /^[0-9a-f]{12}$/.test(root.key)

    property string path: root.template
    property string pending: ""
    property bool hasInstalled: false
    property string installedKey: ""

    onKeyChanged: Qt.callLater(root.write)

    function svg() {
        const t = tpl.text()
        if (t.indexOf("<svg") < 0)
            return ""
        return t.replace(/#e8f5da/gi, root.fill).replace(/#ddf5fa/gi, root.core)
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
