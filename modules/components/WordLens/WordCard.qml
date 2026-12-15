pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.settings
import qs.modules.utils
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    required property var lens

    readonly property var w: root.lens.word
    readonly property bool loading: root.lens.busy && !root.w
    readonly property string displayFont: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property var reg: root.w?.register ?? null
    readonly property var ctx: root.w?.context ?? null

    property real p: 0

    function esc(s) {
        return String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function regColor(level) {
        if (level === 1)
            return Colors.error
        if (level === 4)
            return Colors.tertiary
        return Colors.surfaceVariantText
    }

    width: 392
    height: body.implicitHeight + 32
    radius: 26
    color: Colors.surfaceContainer
    opacity: root.p
    transform: Translate { y: (1 - root.p) * -10 }

    Behavior on height { SpatialAnim { speed: "fast" } }
    Behavior on p { EffectsAnim { speed: "default" } }
    Component.onCompleted: root.p = 1

    RectangularShadow {
        z: -1
        anchors.fill: parent
        radius: parent.radius
        blur: 22
        spread: 0
        offset.y: 6
        color: Qt.alpha(Colors.shadow ?? "#000000", 0.45)
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: body
        x: 16
        y: 16
        width: parent.width - 32
        spacing: 12
        clip: true

        Column {
            visible: root.lens.mode === "empty"
            width: parent.width
            spacing: 8

            Row {
                spacing: 10
                MaterialIconSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "text_select_start"
                    iconSize: 22
                    customColor: Colors.primary
                }
                CustomText {
                    anchors.verticalCenter: parent.verticalCenter
                    content: "Select some text first"
                    size: 16
                    weight: 600
                }
            }
            CustomText {
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                content: "Highlight a word to see its meaning and better options, or a paragraph to check your writing. Then press Super + D."
                size: 13
                customColor: Colors.surfaceVariantText
            }
        }

        Item {
            visible: root.lens.mode === "word"
            width: parent.width
            height: Math.max(head.implicitHeight, 40)

            M3IconButton {
                id: backBtn
                visible: root.lens.history.length > 0
                anchors.verticalCenter: parent.verticalCenter
                icon: "arrow_back"
                iconSize: 20
                tip: "Back (Backspace)"
                onClicked: root.lens.back()
            }

            Column {
                id: head
                anchors.left: backBtn.visible ? backBtn.right : parent.left
                anchors.leftMargin: backBtn.visible ? 6 : 0
                anchors.right: sayBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                CustomText {
                    width: parent.width
                    content: root.w?.word ?? root.lens.text
                    family: root.displayFont
                    size: 26
                    weight: 400
                    customColor: Colors.primary
                }
                Row {
                    spacing: 8
                    CustomText {
                        visible: (root.w?.ipa ?? "") !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        content: root.w?.ipa ?? ""
                        size: 13
                        customColor: Colors.surfaceVariantText
                    }
                    WordChip {
                        visible: root.lens.voiceLabel !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        height: 20
                        label: root.lens.voiceLabel + " voice"
                        clickable: true
                        onClicked: root.lens.nextVoice()
                    }
                }
            }

            M3IconButton {
                id: sayBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                icon: root.lens.speaking !== "" && root.lens.speaking === root.lens.clean(root.w?.word ?? root.lens.text) ? "graphic_eq" : "volume_up"
                iconSize: 22
                iconFill: 1
                enabledButton: root.lens.mode === "word"
                tip: "Say it (P) · right-click or V switches accent"
                onClicked: root.lens.say()
                onRightClicked: root.lens.nextVoice()
            }
        }

        M3ButtonGroup {
            visible: root.lens.mode === "word"
            width: parent.width
            fillWidth: true
            iconSize: 16
            textSize: 12
            model: [
                { value: 0, label: "Meaning", icon: "menu_book" },
                { value: 1, label: "Better word", icon: "swap_horiz" }
            ]
            activeCheck: v => root.lens.tab === v
            onSegmentClicked: v => root.lens.tab = v
        }

        Row {
            visible: root.lens.mode === "word" && root.lens.busy
            spacing: 10
            CustomCircularLoader {
                anchors.verticalCenter: parent.verticalCenter
                size: 24
                trackWidth: 3
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "Looking up…"
                size: 13
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.lens.mode === "word" && root.lens.error !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            content: root.lens.error
            size: 13
            customColor: Colors.error
        }

        Column {
            visible: root.lens.mode === "word" && !!root.w && root.lens.tab === 0 && !root.lens.busy
            width: parent.width
            spacing: 12

            Flow {
                width: parent.width
                spacing: 6

                WordChip {
                    visible: (root.w?.senses?.[0]?.pos ?? "") !== ""
                    label: root.w?.senses?.[0]?.pos ?? ""
                    filled: true
                }
                WordChip {
                    visible: !!root.reg
                    label: root.reg ? (root.reg.label + (root.reg.note ? " · " + root.reg.note : "")) : ""
                    tint: root.regColor(root.reg?.level ?? 3)
                }
            }

            CustomText {
                visible: root.w && !root.w.found
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                content: "Not in the dictionary. Check the spelling, or try the base form of the word."
                size: 13
                customColor: Colors.surfaceVariantText
            }

            Repeater {
                model: root.w?.senses ?? []

                delegate: Row {
                    id: sense
                    required property var modelData
                    required property int index
                    width: body.width
                    spacing: 8

                    CustomText {
                        width: 14
                        content: String(sense.index + 1)
                        size: 13
                        weight: 500
                        customColor: Colors.outline
                        verticalAlignment: Text.AlignTop
                    }

                    Column {
                        width: parent.width - 22
                        spacing: 4

                        CustomText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            elide: Text.ElideNone
                            content: sense.modelData.def
                            size: 13
                        }
                        Item {
                            visible: (sense.modelData.ex ?? "") !== ""
                            width: parent.width
                            height: exText.implicitHeight

                            CustomText {
                                id: exText
                                width: parent.width - 26
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                                content: "“" + (sense.modelData.ex ?? "") + "”"
                                font.italic: true
                                size: 12
                                customColor: exMouse.containsMouse ? Colors.surfaceText : Colors.surfaceVariantText
                            }
                            MaterialIconSymbol {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                content: root.lens.speaking === root.lens.clean(sense.modelData.ex ?? "") ? "graphic_eq" : "volume_up"
                                iconSize: 16
                                fill: 1
                                customColor: exMouse.containsMouse ? Colors.primary : Colors.outline
                            }
                            MouseArea {
                                id: exMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.lens.speak(sense.modelData.ex)
                            }
                        }
                        CustomText {
                            visible: sense.index > 0 && sense.modelData.pos !== (root.w?.senses?.[0]?.pos ?? "")
                            content: sense.modelData.pos
                            size: 11
                            customColor: Colors.outline
                        }
                    }
                }
            }

            Column {
                visible: (root.w?.similar ?? []).length > 0
                width: parent.width
                spacing: 6

                CustomText {
                    content: "SIMILAR · press 1–4 to look one up"
                    size: 10
                    weight: 500
                    font.letterSpacing: 0.8
                    customColor: Colors.outline
                }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: root.w?.similar ?? []
                        delegate: WordChip {
                            required property var modelData
                            required property int index
                            label: (index + 1) + "  " + modelData
                            clickable: true
                            onClicked: root.lens.lookupOther(modelData)
                        }
                    }
                }
            }
        }

        Column {
            visible: root.lens.mode === "word" && !!root.w && root.lens.tab === 1 && !root.lens.busy
            width: parent.width
            spacing: 10

            Flow {
                width: parent.width
                spacing: 8
                CustomText {
                    height: 26
                    content: "Replace “" + (root.w?.word ?? "") + "”"
                    size: 13
                    weight: 600
                }
                WordChip {
                    visible: (root.reg?.level ?? 3) === 1
                    label: root.reg?.note || "informal"
                    tint: Colors.error
                }
            }

            Rectangle {
                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                width: parent.width
                height: preview.implicitHeight + 20
                radius: 16
                color: Colors.surfaceContainerLow

                Text {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: preview
                    x: 12
                    y: 10
                    width: parent.width - 24
                    wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                    font.family: Appearance.fontFamily
                    font.pixelSize: 13
                    color: Colors.surfaceVariantText
                    lineHeight: 1.15
                    readonly property string alt: root.esc(root.lens.chosen?.w ?? "")
                    readonly property string old: root.esc(root.ctx?.match ?? root.w?.word ?? "")
                    readonly property string swapped: "<s><font color='" + Colors.outline + "'>" + old + "</font></s> <b><font color='" + Colors.primary + "'>" + alt + "</font></b>"
                    text: root.ctx
                        ? root.esc(root.ctx.before) + swapped + root.esc(root.ctx.after)
                        : swapped
                }
            }

            CustomText {
                visible: !!root.ctx?.intensifier
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                content: "Tip: select “" + (root.ctx?.intensifier ?? "") + " " + (root.w?.word ?? "") + "” to swap both words for one strong word."
                size: 12
                customColor: Colors.tertiary
            }

            Column {
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.lens.alts
                    delegate: WordAltRow {
                        required property var modelData
                        required property int index
                        width: body.width
                        alt: modelData
                        number: index + 1
                        selected: index === root.lens.altIndex
                        onPicked: root.lens.altIndex = index
                        onSwapped: root.lens.typeBack(modelData.w)
                    }
                }
            }

            CustomText {
                visible: root.lens.alts.length === 0
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                content: "No close alternatives found for this word."
                size: 13
                customColor: Colors.surfaceVariantText
            }

            CustomText {
                visible: root.lens.alts.some(a => a.fit)
                width: parent.width
                content: "Top picks fit the word after it (" + (root.ctx?.rc ?? "") + "). Bars show how formal each word is."
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                size: 11
                customColor: Colors.outline
            }
        }

        Row {
            visible: root.lens.mode === "word" && !!root.w && !root.lens.busy
            width: parent.width
            spacing: 6

            M3Button {
                visible: root.lens.tab === 0
                size: "xsmall"
                variant: root.lens.saved ? "tonal" : "filled"
                icon: root.lens.saved ? "bookmark_added" : "bookmark_add"
                label: root.lens.saved ? "Saved" : "Save word"
                iconFill: 1
                onClicked: root.lens.save()
            }
            M3Button {
                visible: root.lens.tab === 1 && !!root.lens.chosen
                size: "xsmall"
                variant: "filled"
                icon: "swap_horiz"
                label: "Swap in “" + (root.lens.chosen?.w ?? "") + "”"
                onClicked: root.lens.typeBack(root.lens.chosen.w)
            }
            M3Button {
                visible: root.lens.tab === 0
                size: "xsmall"
                variant: "text"
                icon: "menu_book"
                label: "Journal"
                onClicked: root.lens.openJournal(root.lens.saved ? (root.w?.word ?? "") : "")
            }
            M3Button {
                size: "xsmall"
                variant: "tonal"
                icon: "content_copy"
                label: "Copy"
                onClicked: root.lens.copy(root.lens.tab === 1 && root.lens.chosen ? root.lens.chosen.w : root.w?.word)
            }
        }

        CustomText {
            visible: root.lens.mode === "word"
            width: parent.width
            content: root.lens.tab === 0 ? "Tab better words · P say · E example · V accent · S save" : "↑↓ choose · Enter swaps it in · P say it · Tab meaning"
            size: 11
            customColor: Colors.outline
        }
    }
}
