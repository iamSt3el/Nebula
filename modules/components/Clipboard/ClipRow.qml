import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

ClippingRectangle {
    id: row

    required property var modelData
    required property int index
    required property Item panel

    readonly property string entry: row.modelData
    readonly property string entryId: ServiceCliphist.getEntryId(row.entry)
    readonly property string kind: ServiceCliphist.kindOf(row.entry)
    readonly property string brief: ServiceCliphist.getEntryText(row.entry).trim()
    property string full: ""
    readonly property string shown: {
        const t = row.full !== "" ? row.full.replace(/\s+$/, "") : row.brief
        return t.length > 4000 ? t.slice(0, 4000) + "…" : t
    }
    readonly property bool active: row.index === row.panel.activeIndex
    readonly property bool mono: row.kind === "code" || row.kind === "path"
    readonly property bool cropping: row.active && row.panel.cropMode && row.kind === "image"
    readonly property int pickAt: row.panel.picked.indexOf(row.entryId)
    readonly property bool pinned: row.panel.pins.indexOf(row.entryId) >= 0
    readonly property bool leaving: row.panel.leaving === row.entryId
    readonly property bool last: row.index === row.panel.visibleEntries.length - 1

    readonly property color tone: row.kind === "color" ? ServiceCliphist.colorOf(row.entry) : "transparent"
    readonly property color ink: row.tone.hslLightness > 0.58 || row.tone.a < 0.4 ? "#1b1b1f" : "#ffffff"
    readonly property var facts: row.kind === "color" ? ServiceCliphist.colorFacts(row.tone) : null
    readonly property string host: row.kind === "link" ? row.brief.replace(/^https?:\/\/(www\.)?/, "").split("/")[0] : ""
    readonly property string rest: row.kind === "link" ? row.brief.replace(/^https?:\/\/[^\/]+/, "") : ""

    readonly property real closedH: row.kind === "image" ? 84 : 46
    readonly property real openTop: row.kind === "image" ? (picLoader.item ? picLoader.item.openH : 84)
        : row.kind === "color" ? 92 : Math.max(46, (fullLoader.item ? fullLoader.item.implicitHeight : 0) + 24)
    readonly property real openH: row.openTop + 48
    readonly property real topH: row.closedH + (row.openTop - row.closedH) * row.t

    property bool settled: false
    property real t: row.active ? 1 : 0
    Behavior on t { enabled: row.settled; SpatialAnim { speed: "move" } }
    property real gone: row.leaving ? 1 : 0
    Behavior on gone { EffectsAnim { speed: "default" } }

    readonly property real rise: {
        const e = row.panel.enterT
        if (e >= 1)
            return 1
        const k = Math.max(0, Math.min(1, (e * 620 - Math.min(row.index, 9) * 30) / 320))
        return 1 - Math.pow(1 - k, 3)
    }

    width: ListView.view ? ListView.view.width : 0
    height: (row.closedH + (row.openH - row.closedH) * row.t) * (1 - row.gone)
    opacity: row.rise * (1 - row.gone)
    transform: Translate { y: (1 - row.rise) * 18 }

    readonly property real edgeTop: row.index === 0 ? 18 : 8
    readonly property real edgeBottom: row.last ? 18 : 8
    topLeftRadius: row.edgeTop + (22 - row.edgeTop) * row.t
    topRightRadius: row.topLeftRadius
    bottomLeftRadius: row.edgeBottom + (22 - row.edgeBottom) * row.t
    bottomRightRadius: row.bottomLeftRadius

    color: row.active || hover.hovered ? Colors.surfaceContainerHigh : Colors.surfaceContainer
    Behavior on color { EffectsColorAnim { speed: "fast" } }

    function decode() {
        if (row.active && row.full === "" && row.kind !== "image")
            ServiceCliphist.decodeText(row.entry)
    }

    onActiveChanged: row.decode()
    onOpenHChanged: if (row.active) row.panel.openExtra = row.openH - row.closedH
    Component.onCompleted: {
        row.decode()
        row.settled = true
        if (row.active)
            row.panel.openExtra = row.openH - row.closedH
    }

    Connections {
        target: ServiceCliphist
        enabled: row.active
        function onTextDecoded(id, text) {
            if (id === row.entryId && text !== "")
                row.full = text
        }
    }

    Connections {
        target: row.panel
        enabled: row.active
        function onAskOcr() { row.panel.runOcr(row.entry) }
        function onAskCrop() {
            if (cropLoader.item && cropLoader.item.usable)
                row.panel.runCrop(row.entry, cropLoader.item.area)
        }
    }

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            row.panel.select(row.index)
            row.panel.focusSearch()
            if (mouse.button === Qt.MiddleButton || (mouse.modifiers & Qt.ControlModifier))
                row.panel.togglePick(row.entry)
        }
        onDoubleClicked: row.panel.copyEntry(row.entry)
    }

    Loader {
        id: picLoader
        active: row.kind === "image"
        width: row.width
        height: row.topH
        sourceComponent: ClipPicture {
            entry: row.entry
            openT: row.t
            closedH: row.closedH

            Rectangle {
                anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                width: sizeText.implicitWidth + 18
                height: 24
                radius: 12
                color: Qt.alpha(Colors.surfaceContainerLowest, 0.82)
                visible: !row.cropping
                CustomText {
                    id: sizeText
                    anchors.centerIn: parent
                    content: {
                        const d = ServiceCliphist.getImageDimensions(row.entry)
                        return d.width + " × " + d.height
                    }
                    size: 12
                }
            }
        }
    }

    Loader {
        id: cropLoader
        active: row.cropping && picLoader.item !== null
        width: row.width
        height: row.topH
        sourceComponent: ClipCrop { picture: picLoader.item }
    }

    Rectangle {
        visible: row.kind === "color"
        width: row.width
        height: row.topH
        color: row.tone

        CustomText {
            id: toneName
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            content: row.kind === "color" ? row.brief : ""
            size: 15
            weight: 600
            customColor: row.ink
        }

        Column {
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            spacing: 2
            opacity: Math.max(0, row.t * 2 - 1)
            visible: opacity > 0.01
            Repeater {
                model: (row.facts ?? []).filter(f => f !== row.brief.toLowerCase())
                CustomText {
                    required property var modelData
                    anchors.right: parent.right
                    content: modelData
                    size: 13
                    customColor: row.ink
                }
            }
        }
    }

    Item {
        visible: row.kind !== "image" && row.kind !== "color"
        width: row.width
        height: row.topH

        MaterialIconSymbol {
            id: glyph
            x: 14
            y: 14
            content: ServiceCliphist.kindIcon(row.kind)
            iconSize: 18
            customColor: row.active ? Colors.primary : Colors.outline
        }

        RowLayout {
            x: 44
            width: row.width - 44 - (mark.visible ? 40 : 16)
            height: 46
            spacing: 0
            opacity: Math.max(0, 1 - row.t * 2.5)
            visible: opacity > 0.01

            CustomText {
                visible: row.host !== ""
                content: row.host
                size: 14
                weight: 600
            }
            CustomText {
                Layout.fillWidth: true
                content: row.kind === "link" ? row.rest : row.brief.replace(/\s+/g, " ")
                size: row.mono ? 13 : 14
                maximumLineCount: 1
                textFormat: Text.PlainText
                family: row.mono ? "monospace" : Appearance.fontFamily
                customColor: row.kind === "link" ? Colors.outline : Colors.surfaceText
            }
        }

        Loader {
            id: fullLoader
            active: (row.active || row.t > 0.01) && row.kind !== "image" && row.kind !== "color"
            x: 44
            y: 13
            width: row.width - 44 - 16
            opacity: Math.max(0, Math.min(1, row.t * 2.5 - 0.6))
            sourceComponent: CustomText {
                content: row.shown
                size: row.mono ? 13 : 14
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                lineHeight: 1.15
                maximumLineCount: 14
                family: row.mono ? "monospace" : Appearance.fontFamily
            }
        }
    }

    Rectangle {
        id: mark
        visible: row.pickAt >= 0
        anchors { right: parent.right; top: parent.top; rightMargin: 11; topMargin: 11 }
        width: 24
        height: 24
        radius: 12
        color: Colors.tertiary
        CustomText {
            anchors.centerIn: parent
            content: row.pickAt + 1
            size: 12
            weight: 700
            customColor: Colors.tertiaryText
        }
    }

    Loader {
        active: row.t > 0.01
        x: 8
        y: row.topH + (row.kind === "image" || row.kind === "color" ? 8 : 4)
        width: row.width - 16
        height: 32
        opacity: Math.max(0, Math.min(1, row.t * 1.8 - 0.8))
        sourceComponent: RowLayout {
            spacing: 2

            component Act: M3Button {
                size: "xsmall"
                variant: "text"
                property string tip: ""
                HoverHandler { id: actHover }
                CustomToolTip { content: parent.tip; visible: parent.tip !== "" && actHover.hovered }
            }

            M3Button {
                size: "xsmall"
                icon: row.cropping ? "crop" : "content_copy"
                label: row.cropping ? "Copy crop" : "Copy"
                onClicked: row.cropping ? row.panel.askCrop() : row.panel.copyEntry(row.entry)
            }
            Act {
                visible: row.cropping
                label: "Cancel"
                onClicked: row.panel.cropMode = false
            }
            Act {
                visible: row.kind === "image" && !row.cropping
                icon: "crop"
                label: "Crop"
                onClicked: row.panel.cropMode = true
            }
            Act {
                visible: row.kind === "image" && !row.cropping
                icon: "text_fields"
                label: "Copy text"
                onClicked: row.panel.askOcr()
            }
            Act {
                visible: row.kind === "link" || row.kind === "path"
                icon: "open_in_new"
                label: "Open"
                onClicked: row.panel.openEntry(row.entry, row.kind)
            }
            Act {
                visible: row.kind === "color"
                label: "As RGB"
                onClicked: row.panel.copyText(row.facts[1])
            }
            Act {
                visible: row.kind === "color"
                label: "As HSL"
                onClicked: row.panel.copyText(row.facts[2])
            }
            CustomText {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                content: {
                    if (row.cropping)
                        return "Drag over the part you want"
                    if (row.full === "" || row.kind === "color" || row.kind === "link" || row.kind === "image")
                        return ""
                    const n = row.full.length
                    const lines = row.full.replace(/\s+$/, "").split("\n").length
                    return n.toLocaleString(Qt.locale("en_US"), "f", 0) + (n === 1 ? " character" : " characters") + (lines > 1 ? ", " + lines + " lines" : "")
                }
                size: 12
                customColor: Colors.outline
            }
            Act {
                visible: !row.cropping
                Layout.preferredWidth: 36
                icon: row.pinned ? "keep_off" : "keep"
                tip: row.pinned ? "Unpin" : "Pin"
                onClicked: row.panel.togglePin(row.entry)
            }
            Act {
                visible: !row.cropping
                Layout.preferredWidth: 36
                icon: "delete"
                tip: "Remove"
                onClicked: row.panel.remove(row.entry)
            }
        }
    }
}
