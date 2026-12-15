pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.settings
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    required property var lens
    property string focusWord: ""

    readonly property string displayFont: SettingsConfig.general.displayFont ?? "Titan One"

    property string filter: "all"
    property int index: 0
    property string practiceWord: ""
    property var result: null
    property string confirmWord: ""

    property bool reviewing: false
    property var reviewList: []
    property int reviewPos: 0
    property bool revealed: false
    property int reviewKnew: 0

    property real p: 0

    readonly property var entries: {
        const all = ServiceWords.journal.slice()
        const now = ServiceWords.nowSec
        let list
        if (root.filter === "due")
            list = all.filter(e => (e.due ?? 0) <= now).sort((a, b) => (a.due ?? 0) - (b.due ?? 0))
        else if (root.filter === "learning")
            list = all.filter(e => (e.stage ?? 1) < 3).sort((a, b) => (b.added ?? 0) - (a.added ?? 0))
        else if (root.filter === "used")
            list = all.filter(e => (e.stage ?? 1) >= 3).sort((a, b) => (b.practiced ?? 0) - (a.practiced ?? 0))
        else
            list = all.sort((a, b) => (b.added ?? 0) - (a.added ?? 0))
        return list
    }
    readonly property var current: root.entries.length > 0 ? root.entries[Math.min(root.index, root.entries.length - 1)] : null
    readonly property real preferredHeight: 18 + head.implicitHeight + 12 + 10 + hint.implicitHeight + 16
        + (root.reviewing ? 400 : root.entries.length === 0 ? 180 : list.contentHeight)
    readonly property var card: root.reviewing && root.reviewPos < root.reviewList.length ? root.reviewList[root.reviewPos] : null

    function select(word) {
        const i = root.entries.findIndex(e => (e.w ?? "").toLowerCase() === String(word).toLowerCase())
        if (i >= 0)
            root.index = i
    }

    function startReview() {
        const list = ServiceWords.due.slice().sort((a, b) => (a.due ?? 0) - (b.due ?? 0))
        if (list.length === 0)
            return
        root.reviewList = list
        root.reviewPos = 0
        root.reviewKnew = 0
        root.revealed = false
        root.reviewing = true
        ServiceWords.speak(list[0].w)
    }

    function answer(knew) {
        if (!root.card || !root.revealed)
            return
        ServiceWords.review(root.card.w, knew)
        if (knew)
            root.reviewKnew += 1
        root.reviewPos += 1
        root.revealed = false
        if (root.card)
            ServiceWords.speak(root.card.w)
    }

    function practise(word) {
        root.result = null
        root.practiceWord = word
        Qt.callLater(() => {
            const it = list.itemAtIndex(root.index)
            if (it)
                it.focusInput()
        })
    }

    function stopPractice() {
        root.practiceWord = ""
        root.result = null
        root.lens.refocus()
    }

    function remove(word) {
        if (root.confirmWord === word) {
            ServiceWords.remove(word)
            root.confirmWord = ""
        } else {
            root.confirmWord = word
        }
    }

    function handleKey(event) {
        const k = event.key
        if (root.reviewing) {
            if (k === Qt.Key_Escape)
                root.reviewing = false
            else if (k === Qt.Key_Space || k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (!root.card)
                    root.reviewing = false
                else if (!root.revealed)
                    root.revealed = true
                else
                    root.answer(true)
            } else if (k === Qt.Key_1)
                root.answer(false)
            else if (k === Qt.Key_2)
                root.answer(true)
            else if (k === Qt.Key_P && root.card)
                ServiceWords.speak(root.card.w)
            else
                return false
            return true
        }
        if (k === Qt.Key_Escape)
            root.lens.close()
        else if (k === Qt.Key_Down || k === Qt.Key_J) {
            root.index = Math.min(root.index + 1, Math.max(0, root.entries.length - 1))
            root.confirmWord = ""
        } else if (k === Qt.Key_Up || k === Qt.Key_K) {
            root.index = Math.max(0, root.index - 1)
            root.confirmWord = ""
        } else if (k === Qt.Key_P && root.current)
            ServiceWords.speak(root.current.w)
        else if ((k === Qt.Key_U || k === Qt.Key_Return || k === Qt.Key_Enter) && root.current)
            root.practise(root.current.w)
        else if (k === Qt.Key_R)
            root.startReview()
        else if (k === Qt.Key_Delete && root.current)
            root.remove(root.current.w)
        else if (k === Qt.Key_Tab) {
            const order = ["all", "due", "learning", "used"]
            root.filter = order[(order.indexOf(root.filter) + 1) % order.length]
            root.index = 0
        } else
            return false
        return true
    }

    onFilterChanged: {
        root.practiceWord = ""
        root.confirmWord = ""
    }

    Connections {
        target: ServiceWords
        function onPracticed(r) {
            if (r.word === root.practiceWord)
                root.result = r
        }
    }

    Component.onCompleted: {
        root.p = 1
        if (root.focusWord !== "")
            Qt.callLater(root.select, root.focusWord)
    }

    radius: 28
    color: Colors.surfaceContainer
    opacity: root.p
    transform: Translate { y: (1 - root.p) * 16 }

    Behavior on p { EffectsAnim { speed: "default" } }

    RectangularShadow {
        z: -1
        anchors.fill: parent
        radius: parent.radius
        blur: 24
        spread: 0
        offset.y: 6
        color: Qt.alpha(Colors.shadow ?? "#000000", 0.45)
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: head
        x: 20
        y: 18
        width: parent.width - 40
        spacing: 12

        Item {
            width: parent.width
            height: 44

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                CustomText {
                    content: "Word journal"
                    family: root.displayFont
                    size: 22
                    weight: 400
                    customColor: Colors.primary
                }
                CustomText {
                    content: ServiceWords.total + (ServiceWords.total === 1 ? " word" : " words") + " · " + ServiceWords.thisWeek + " this week · "
                             + ServiceWords.usedCount + " used in a sentence"
                    size: 12
                    customColor: Colors.surfaceVariantText
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                M3Button {
                    visible: !root.reviewing && ServiceWords.due.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    size: "xsmall"
                    variant: "filled"
                    icon: "style"
                    label: "Review " + ServiceWords.due.length
                    onClicked: root.startReview()
                }
                M3IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "close"
                    tip: "Close (Esc)"
                    onClicked: root.reviewing ? (root.reviewing = false) : root.lens.close()
                }
            }
        }

        M3ButtonGroup {
            visible: !root.reviewing
            width: parent.width
            fillWidth: true
            iconSize: 15
            textSize: 12
            model: [
                { value: "all", label: "All", icon: "dictionary" },
                { value: "due", label: "To review" + (ServiceWords.due.length ? " " + ServiceWords.due.length : ""), icon: "style" },
                { value: "learning", label: "Learning", icon: "school" },
                { value: "used", label: "Used", icon: "task_alt" }
            ]
            activeCheck: v => root.filter === v
            onSegmentClicked: v => {
                root.filter = v
                root.index = 0
            }
        }
    }

    ListView {
        id: list
        visible: !root.reviewing
        anchors.top: head.bottom
        anchors.topMargin: 12
        anchors.bottom: hint.top
        anchors.bottomMargin: 10
        x: 20
        width: parent.width - 40
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: root.entries
        currentIndex: root.index
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

        delegate: JournalEntry {
            required property var modelData
            required property int index
            width: list.width
            entry: modelData
            selected: index === root.index
            practising: root.practiceWord !== "" && root.practiceWord === modelData.w
            result: root.result
            confirmDelete: root.confirmWord === modelData.w
            onPicked: {
                root.index = index
                if (root.practiceWord !== modelData.w)
                    root.practiceWord = ""
                root.confirmWord = ""
            }
            onPracticeRequested: {
                root.index = index
                root.practise(modelData.w)
            }
            onPracticeClosed: root.stopPractice()
            onDeleteRequested: root.remove(modelData.w)
        }
    }

    ScrollFade {
        visible: !root.reviewing
        anchors.fill: list
        flickable: list
        color: Colors.surfaceContainer
        size: 18
    }

    Column {
        visible: !root.reviewing && root.entries.length === 0
        anchors.centerIn: list
        width: list.width - 40
        spacing: 8

        MaterialIconSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            content: root.filter === "due" ? "celebration" : "bookmark_add"
            iconSize: 32
            customColor: Colors.outline
        }
        CustomText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            content: root.filter === "due" ? "Nothing to review right now."
                   : root.filter === "used" ? "Words you use correctly in your own sentence land here."
                   : "No saved words yet. Press S on a word card, or Save on the word of the day."
            size: 13
            customColor: Colors.surfaceVariantText
        }
    }

    Item {
        visible: root.reviewing
        anchors.top: head.bottom
        anchors.topMargin: 4
        anchors.bottom: hint.top
        anchors.bottomMargin: 10
        x: 20
        width: parent.width - 40

        Column {
            visible: !!root.card
            anchors.centerIn: parent
            width: parent.width
            spacing: 14

            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: (root.reviewPos + 1) + " of " + root.reviewList.length
                size: 12
                customColor: Colors.outline
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: root.card?.w ?? ""
                    family: root.displayFont
                    size: 38
                    weight: 400
                    customColor: Colors.primary
                }
                M3IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "volume_up"
                    iconFill: 1
                    iconSize: 22
                    tip: "Say it (P)"
                    onClicked: ServiceWords.speak(root.card.w)
                }
            }

            CustomText {
                visible: !root.revealed
                anchors.horizontalCenter: parent.horizontalCenter
                content: "Do you remember what it means? Say it out loud, then press Space."
                size: 13
                customColor: Colors.surfaceVariantText
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                visible: root.revealed
                width: parent.width
                height: revealCol.implicitHeight + 24
                radius: 18
                color: Colors.surfaceContainerHigh

                Column {
                    id: revealCol
                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 6
                    CustomText {
                        width: parent.width
                        content: root.card?.def || "No definition saved."
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        size: 14
                    }
                    Text {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        visible: (root.card?.ctx ?? "") !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        textFormat: Text.StyledText
                        font.family: Appearance.fontFamily
                        font.pixelSize: 12
                        font.italic: true
                        color: Colors.surfaceVariantText
                        text: "“" + String(root.card?.ctx ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;") + "”"
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                M3Button {
                    visible: !root.revealed
                    size: "small"
                    variant: "filled"
                    icon: "visibility"
                    label: "Show meaning"
                    onClicked: root.revealed = true
                }
                M3Button {
                    visible: root.revealed
                    size: "small"
                    variant: "tonal"
                    icon: "replay"
                    label: "Not yet  1"
                    onClicked: root.answer(false)
                }
                M3Button {
                    visible: root.revealed
                    size: "small"
                    variant: "filled"
                    icon: "check"
                    label: "Knew it  2"
                    onClicked: root.answer(true)
                }
            }
        }

        Column {
            visible: !root.card
            anchors.centerIn: parent
            spacing: 10
            MaterialIconSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                content: "celebration"
                fill: 1
                iconSize: 36
                customColor: Colors.primary
            }
            CustomText {
                anchors.horizontalCenter: parent.horizontalCenter
                content: "Review done · you knew " + root.reviewKnew + " of " + root.reviewList.length
                size: 15
                weight: 600
            }
            M3Button {
                anchors.horizontalCenter: parent.horizontalCenter
                size: "xsmall"
                variant: "tonal"
                label: "Back to journal"
                onClicked: root.reviewing = false
            }
        }
    }

    CustomText {
        id: hint
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        x: 20
        width: parent.width - 40
        content: root.reviewing ? "Space shows the meaning · 1 not yet · 2 knew it · P say · Esc stop"
                                : "↑↓ choose · P say · U use it in a sentence · R review · Tab filter · Del remove"
        size: 11
        customColor: Colors.outline
    }
}
