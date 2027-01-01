import QtQuick

QtObject {
    id: hold

    property Item host: null
    property bool shown: false
    property bool lingering: false
    property real grow: 1
    property real size: 0
    property bool bare: false
    property var live: ({})
    property var kept: null
    readonly property var view: hold.shown || !hold.lingering || !hold.kept ? hold.live : hold.kept
    readonly property bool narrow: hold.size <= (hold.host ? hold.host.barH ?? 40 : 40) + 1
    readonly property real fade: {
        if (hold.grow === 1)
            return 1
        const x = Math.max(0, Math.min(1, hold.narrow ? (hold.grow - 0.4) / 0.5
            : hold.bare ? (hold.grow - 0.5) / 0.45 : (hold.grow - 0.8) / 0.2))
        return x * x * (3 - 2 * x)
    }

    onLiveChanged: Qt.callLater(hold.note)
    onShownChanged: Qt.callLater(hold.note)

    function note() {
        if (hold && hold.shown)
            hold.kept = hold.live
    }
}
