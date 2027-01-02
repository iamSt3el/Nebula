import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: container
    color: Settings.layoutColor

    signal closed
    signal askOcr
    signal askCrop

    readonly property real maxContentH: 660
    property string filter: "all"
    property int activeIndex: 0
    property var picked: []
    property string leaving: ""
    property bool cropMode: false
    property bool confirmWipe: false
    property string note: ""
    property real openExtra: 48
    property real enterT: 0

    readonly property var pins: SettingsConfig.general.clipboardPins ?? []
    readonly property var visibleEntries: container.filter === "all" ? ServiceCliphist.filteredEntries
        : ServiceCliphist.filteredEntries.filter(e => ServiceCliphist.familyOf(e) === container.filter)
    readonly property string activeEntry: container.visibleEntries[container.activeIndex] ?? ""
    readonly property var pinnedEntries: container.pins.length === 0 ? []
        : container.pins.map(id => ServiceCliphist.entries.find(e => ServiceCliphist.getEntryId(e) === id)).filter(e => e !== undefined)
    readonly property bool pinsShown: container.filter === "all" && searchInput.text === "" && container.pinnedEntries.length > 0
    readonly property real listWant: {
        const list = container.visibleEntries
        if (list.length === 0)
            return 150
        if (list.length > 14)
            return container.maxContentH
        return list.reduce((h, e) => h + 3 + (ServiceCliphist.entryIsImage(e) ? 84 : 46), -3) + container.openExtra
    }

    readonly property var filters: [
        { value: "all",   icon: "stacks",  tip: "Everything" },
        { value: "text",  icon: "notes",   tip: "Text" },
        { value: "image", icon: "image",   tip: "Images" },
        { value: "link",  icon: "link",    tip: "Links" },
        { value: "color", icon: "palette", tip: "Colours" }
    ]

    implicitHeight: Math.min(container.maxContentH, 12 + 48 + 10 + (container.pinsShown ? 44 : 0) + container.listWant + 8 + 36 + 8)

    function focusSearch() {
        if (!GlobalStates.barEditMode)
            searchInput.forceActiveFocus()
    }

    function say(text) {
        container.note = text
        noteTimer.restart()
    }

    function select(i) {
        const n = container.visibleEntries.length
        if (n === 0)
            return
        container.cropMode = false
        container.activeIndex = Math.max(0, Math.min(i, n - 1))
        follow.left = 0.8
    }

    function setFilter(v) {
        container.filter = v
        container.cropMode = false
        container.activeIndex = 0
        list.positionViewAtBeginning()
    }

    function cycleFilter(dir) {
        const vals = container.filters.map(f => f.value)
        container.setFilter(vals[(vals.indexOf(container.filter) + dir + vals.length) % vals.length])
    }

    function copyEntry(e) {
        if (!e)
            return
        ServiceCliphist.copy(e)
        container.closed()
    }

    function copyText(t) {
        Quickshell.execDetached(["wl-copy", "--", t])
        container.closed()
    }

    function copyPicked() {
        const all = container.picked.map(id => ServiceCliphist.entries.find(e => ServiceCliphist.getEntryId(e) === id)).filter(e => e !== undefined)
        container.picked = []
        if (all.length === 0)
            return
        ServiceCliphist.copyJoined(all)
        container.closed()
    }

    function accept() {
        if (container.cropMode)
            container.askCrop()
        else if (container.picked.length > 0)
            container.copyPicked()
        else
            container.copyEntry(container.activeEntry)
    }

    function togglePick(e) {
        if (!e)
            return
        if (ServiceCliphist.entryIsImage(e)) {
            container.say("Pictures can't be joined, only text")
            return
        }
        const id = ServiceCliphist.getEntryId(e)
        const at = container.picked.indexOf(id)
        container.picked = at >= 0 ? container.picked.filter(p => p !== id) : container.picked.concat([id])
    }

    function togglePin(e) {
        const id = e ? ServiceCliphist.getEntryId(e) : ""
        if (id === "")
            return
        const had = container.pins.indexOf(id) >= 0
        const next = had ? container.pins.filter(p => p !== id) : [id].concat(container.pins)
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, { clipboardPins: next })
    }

    function remove(e) {
        if (!e || container.leaving !== "")
            return
        const id = ServiceCliphist.getEntryId(e)
        if (container.pins.indexOf(id) >= 0)
            container.togglePin(e)
        container.picked = container.picked.filter(p => p !== id)
        container.leaving = id
        leaveTimer.entry = e
        leaveTimer.restart()
    }

    function openEntry(e, kind) {
        const t = ServiceCliphist.getEntryText(e).trim()
        if (kind === "link")
            Qt.openUrlExternally(t)
        else
            Quickshell.execDetached(["xdg-open", Paths.expand(t)])
        container.closed()
    }

    function runOcr(e) {
        if (ocrProc.running)
            return
        container.say("Reading the picture…")
        ocrProc.command = ["bash", "-c", 'printf "%s" "$1" | cliphist decode | tesseract - - --psm 6', "_", e]
        ocrProc.running = true
    }

    function runCrop(e, r) {
        cropProc.command = ["bash", "-c", 'set -o pipefail; printf "%s" "$1" | cliphist decode | magick - -crop "$2" +repage png:- | wl-copy -t image/png', "_", e,
            r.width + "x" + r.height + "+" + r.x + "+" + r.y]
        cropProc.running = true
    }

    function wipe() {
        container.confirmWipe = false
        container.picked = []
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, { clipboardPins: [] })
        ServiceCliphist.wipe()
    }

    function begin() {
        searchInput.text = ""
        ServiceCliphist.updateSearch("")
        container.setFilter("all")
        container.picked = []
        container.leaving = ""
        container.confirmWipe = false
        container.note = ""
        container.focusSearch()
        enterAnim.restart()
    }

    Component.onCompleted: container.begin()
    Component.onDestruction: ServiceCliphist.cleanupAllImages()

    onVisibleEntriesChanged: {
        container.leaving = ""
        if (container.activeIndex >= container.visibleEntries.length)
            container.activeIndex = Math.max(0, container.visibleEntries.length - 1)
    }

    Connections {
        target: GlobalStates
        function onClipboardOpenChanged() {
            if (GlobalStates.clipboardOpen)
                container.begin()
        }
    }

    NumberAnimation {
        id: enterAnim
        target: container
        property: "enterT"
        from: 0
        to: 1
        duration: M3Motion.scaled(620)
    }

    FrameAnimation {
        id: follow
        property real left: 0
        running: follow.left > 0
        onTriggered: {
            follow.left -= follow.frameTime
            const i = container.activeIndex
            const it = list.itemAtIndex(i)
            if (!it) {
                list.positionViewAtIndex(i, ListView.Contain)
                return
            }
            const over = i === container.visibleEntries.length - 1 ? 0 : 24
            const above = i === 0 ? 0 : 24
            let y = Math.max(list.contentY, it.y + it.height + over - list.height)
            y = Math.min(y, it.y - above)
            y = Math.max(list.originY, Math.min(y, list.originY + list.contentHeight - list.height))
            list.contentY += (y - list.contentY) * (1 - Math.exp(-18 * follow.frameTime))
        }
    }

    Timer { id: noteTimer; interval: 2400; onTriggered: container.note = "" }
    Timer { id: wipeTimer; interval: 4000; onTriggered: container.confirmWipe = false }
    Timer {
        id: leaveTimer
        property string entry: ""
        interval: M3Motion.effects.defaultDuration
        onTriggered: ServiceCliphist.deleteEntry(leaveTimer.entry)
    }

    Process {
        id: ocrProc
        stdout: StdioCollector { id: ocrOut }
        onExited: {
            const t = ocrOut.text.replace(/\n{3,}/g, "\n\n").trim()
            if (t === "") {
                container.say("No text in this picture")
                return
            }
            Quickshell.execDetached(["wl-copy", "--", t])
            const words = t.split(/\s+/).length
            container.say("Copied " + words + (words === 1 ? " word" : " words") + " from the picture")
        }
    }

    Process {
        id: cropProc
        onExited: exitCode => {
            container.cropMode = false
            container.say(exitCode === 0 ? "Cropped picture copied" : "This picture couldn't be cropped")
            if (exitCode === 0)
                Qt.callLater(ServiceCliphist.refresh)
        }
    }

    ColumnLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: 8 }
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            radius: 24
            color: Colors.surfaceContainerHigh

            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 7 }
                spacing: 10

                MaterialIconSymbol {
                    content: "search"
                    iconSize: 20
                    customColor: Colors.primary
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        visible: searchInput.text === ""
                        content: "Search clips"
                        size: 14
                        customColor: Colors.outline
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        focus: !GlobalStates.barEditMode
                        selectByMouse: true
                        font.pixelSize: Math.round(14 * Appearance.fontScale)
                        font.weight: Appearance.fontWeight
                        font.family: Appearance.fontFamily
                        color: Colors.surfaceText
                        selectionColor: Qt.alpha(Colors.primary, 0.35)

                        onTextEdited: {
                            ServiceCliphist.updateSearch(searchInput.text)
                            container.cropMode = false
                            container.activeIndex = 0
                            list.positionViewAtBeginning()
                        }

                        Keys.onPressed: event => {
                            const k = event.key
                            const blank = searchInput.text === ""
                            event.accepted = true
                            if (k === Qt.Key_Return || k === Qt.Key_Enter)
                                container.accept()
                            else if (k === Qt.Key_Down)
                                container.select(container.activeIndex + 1)
                            else if (k === Qt.Key_Up)
                                container.select(container.activeIndex - 1)
                            else if (k === Qt.Key_PageDown)
                                container.select(container.activeIndex + 8)
                            else if (k === Qt.Key_PageUp)
                                container.select(container.activeIndex - 8)
                            else if (k === Qt.Key_Home && blank)
                                container.select(0)
                            else if (k === Qt.Key_End && blank)
                                container.select(container.visibleEntries.length - 1)
                            else if (k === Qt.Key_Space && blank)
                                container.togglePick(container.activeEntry)
                            else if (k === Qt.Key_Delete && searchInput.cursorPosition === searchInput.text.length)
                                container.remove(container.activeEntry)
                            else if (k === Qt.Key_P && (event.modifiers & Qt.ControlModifier))
                                container.togglePin(container.activeEntry)
                            else if (k === Qt.Key_Tab)
                                container.cycleFilter(1)
                            else if (k === Qt.Key_Backtab)
                                container.cycleFilter(-1)
                            else if (k === Qt.Key_Escape) {
                                if (container.cropMode)
                                    container.cropMode = false
                                else if (container.picked.length > 0)
                                    container.picked = []
                                else if (!blank) {
                                    searchInput.text = ""
                                    ServiceCliphist.updateSearch("")
                                    container.activeIndex = 0
                                } else
                                    container.closed()
                            } else
                                event.accepted = false
                        }
                    }
                }

                Row {
                    spacing: 2

                    Repeater {
                        model: container.filters

                        Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool on: container.filter === chip.modelData.value
                            width: 34
                            height: 34
                            radius: chip.on ? 17 : 11
                            Behavior on radius { SpatialAnim { speed: "fast" } }
                            color: chip.on ? Colors.secondaryContainer : chipArea.containsMouse ? Colors.surfaceContainerHighest : Qt.alpha(Colors.surfaceContainerHighest, 0)
                            Behavior on color { EffectsColorAnim { speed: "fast" } }

                            MaterialIconSymbol {
                                anchors.centerIn: parent
                                content: chip.modelData.icon
                                iconSize: 19
                                fill: chip.on ? 1 : 0
                                customColor: chip.on ? Colors.secondaryContainerText : Colors.surfaceVariantText
                            }
                            MouseArea {
                                id: chipArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    container.setFilter(chip.modelData.value)
                                    container.focusSearch()
                                }
                            }
                            CustomToolTip { content: chip.modelData.tip; visible: chipArea.containsMouse }
                        }
                    }
                }
            }
        }

        ListView {
            id: pinRow
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            Layout.topMargin: 10
            visible: container.pinsShown
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: container.pinnedEntries }

            header: Item {
                width: 30
                height: 34
                MaterialIconSymbol {
                    anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                    content: "keep"
                    iconSize: 17
                    fill: 1
                    customColor: Colors.tertiary
                }
            }

            delegate: Rectangle {
                id: pin
                required property var modelData
                readonly property string kind: ServiceCliphist.kindOf(pin.modelData)
                readonly property real room: (pinRow.width - 30) / Math.min(3, Math.max(1, pinRow.count)) - 6
                width: Math.min(pin.room, pinLine.implicitWidth + 24)
                height: 34
                radius: 12
                color: pinArea.containsMouse ? Colors.surfaceContainerHigh : Colors.surfaceContainer
                Behavior on color { EffectsColorAnim { speed: "fast" } }

                RowLayout {
                    id: pinLine
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 7

                    Rectangle {
                        visible: pin.kind === "color"
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        radius: 8
                        color: pin.kind === "color" ? ServiceCliphist.colorOf(pin.modelData) : "transparent"
                    }
                    MaterialIconSymbol {
                        visible: pin.kind === "image" || pin.kind === "link"
                        content: ServiceCliphist.kindIcon(pin.kind)
                        iconSize: 16
                        customColor: Colors.outline
                    }
                    CustomText {
                        Layout.fillWidth: true
                        content: {
                            if (pin.kind === "image") {
                                const d = ServiceCliphist.getImageDimensions(pin.modelData)
                                return d.width + " × " + d.height
                            }
                            return ServiceCliphist.getEntryText(pin.modelData).trim().replace(/^https?:\/\//, "").replace(/\s+/g, " ")
                        }
                        size: 13
                        textFormat: Text.PlainText
                        maximumLineCount: 1
                        customColor: Colors.surfaceVariantText
                    }
                }

                MouseArea {
                    id: pinArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => mouse.button === Qt.RightButton ? container.togglePin(pin.modelData) : container.copyEntry(pin.modelData)
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 10

            ListView {
                id: list
                anchors.fill: parent
                spacing: 3
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: -1
                onDraggingChanged: follow.left = 0
                cacheBuffer: 160
                model: ScriptModel { values: container.visibleEntries }
                delegate: ClipRow { panel: container }
            }

            ScrollFade {
                anchors.fill: parent
                flickable: list
                color: container.color
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - 60
                spacing: 8
                visible: container.visibleEntries.length === 0

                MaterialIconSymbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    content: ServiceCliphist.entries.length === 0 ? "content_paste" : "search_off"
                    iconSize: 32
                    customColor: Colors.outline
                }
                CustomText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    content: ServiceCliphist.entries.length === 0 ? "Nothing copied yet. What you copy shows up here."
                        : searchInput.text !== "" ? "Nothing matches “" + searchInput.text + "”" : "None of these yet"
                    size: 14
                    customColor: Colors.surfaceVariantText
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            Layout.topMargin: 8

            component Hint: Row {
                property string keys: ""
                property string label: ""
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: keyText.implicitWidth + 12
                    height: 20
                    radius: 6
                    color: Colors.surfaceContainerHighest
                    CustomText {
                        id: keyText
                        anchors.centerIn: parent
                        content: parent.parent.keys
                        size: 11
                        weight: 600
                        customColor: Colors.surfaceVariantText
                    }
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: parent.label
                    size: 12
                    customColor: Colors.outline
                }
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 4 }
                spacing: 12
                visible: container.note === "" && !container.confirmWipe && container.picked.length === 0

                Hint { keys: "Enter"; label: "copy" }
                Hint { keys: "Space"; label: "pick several" }
                Hint { keys: "Ctrl P"; label: "pin" }
                Hint { keys: "Del"; label: "remove" }
                Item { Layout.fillWidth: true }
                M3Button {
                    Layout.preferredWidth: 36
                    size: "xsmall"
                    variant: "text"
                    icon: "delete_sweep"
                    enabledButton: ServiceCliphist.entries.length > 0
                    onClicked: {
                        container.confirmWipe = true
                        wipeTimer.restart()
                        container.focusSearch()
                    }
                    HoverHandler { id: wipeHover }
                    CustomToolTip { content: "Clear everything"; visible: wipeHover.hovered }
                }
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 6 }
                spacing: 4
                visible: container.note === "" && (container.confirmWipe || container.picked.length > 0)

                CustomText {
                    Layout.fillWidth: true
                    content: container.confirmWipe ? "Remove all " + ServiceCliphist.entries.length + " clips?" : container.picked.length + " picked"
                    size: 14
                }
                M3Button {
                    size: "xsmall"
                    variant: "text"
                    label: container.confirmWipe ? "Keep them" : "Clear"
                    onClicked: {
                        container.confirmWipe = false
                        container.picked = []
                        container.focusSearch()
                    }
                }
                M3Button {
                    size: "xsmall"
                    icon: container.confirmWipe ? "delete_sweep" : "library_add"
                    label: container.confirmWipe ? "Remove all" : "Copy as one"
                    onClicked: container.confirmWipe ? container.wipe() : container.copyPicked()
                }
            }

            CustomText {
                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 6 }
                visible: container.note !== ""
                content: container.note
                size: 14
                customColor: Colors.primary
            }
        }
    }
}
