pragma ComponentBehavior: Bound

import QtQuick

Loader {
    id: root

    property string variant: "veil"
    property var context: null
    property bool preview: false
    property bool exiting: false
    property bool greeter: false
    property bool handoff: false
    property real handoffReveal: 1
    property bool handoffDate: false
    property var handoffRoles: []
    property var sources: ({})
    property url desk: ""
    property url bar: ""
    property bool clockFirst: false
    property bool dozing: false
    property var cfg: root.greeter ? LockSession.greeterCfg : LockSession.lockCfg

    readonly property Item authField: root.item ? root.item.authField : null

    sourceComponent: {
        switch (LockCatalog.normalize(root.variant)) {
        case "deck":     return cDeck
        case "window":   return cWindow
        case "ring":     return cRing
        case "layers":   return cLayers
        case "planet":   return cPlanet
        case "pins":     return cPins
        default:         return cVeil
        }
    }

    Component { id: cVeil;     LockLayoutVeil     { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; handoff: root.handoff; handoffReveal: root.handoffReveal; handoffDate: root.handoffDate; handoffRoles: root.handoffRoles } }
    Component { id: cDeck;     LockLayoutDeck     { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; handoff: root.handoff; handoffReveal: root.handoffReveal; handoffRoles: root.handoffRoles } }
    Component { id: cWindow;   LockLayoutWindow   { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; handoff: root.handoff; handoffReveal: root.handoffReveal; handoffDate: root.handoffDate; handoffRoles: root.handoffRoles } }
    Component { id: cRing;     LockLayoutRing     { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; handoff: root.handoff; handoffReveal: root.handoffReveal; handoffDate: root.handoffDate } }
    Component { id: cLayers; LockLayoutLayers { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; sources: root.sources; desk: root.desk; bar: root.bar } }
    Component { id: cPins; LockLayoutPins { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; sources: root.sources; desk: root.desk; clockFirst: root.clockFirst; dozing: root.dozing } }
    Component { id: cPlanet; LockLayoutPlanet { context: root.context; preview: root.preview; exiting: root.exiting; greeter: root.greeter; cfg: root.cfg; sources: root.sources; desk: root.desk; clockFirst: root.clockFirst; dozing: root.dozing } }
}
