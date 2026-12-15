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

    readonly property var r: root.lens.report
    readonly property var stats: root.r?.stats ?? null
    readonly property string displayFont: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property int nErr: root.lens.issues.filter(i => i.kind === "error").length
    readonly property int nStyle: root.lens.issues.filter(i => i.kind === "style").length
    readonly property int nTip: root.lens.issues.filter(i => i.kind === "tip").length
    readonly property real contentHeight: top.implicitHeight + list.contentHeight + foot.implicitHeight + 64

    property real p: 0

    radius: 28
    color: Colors.surfaceContainer
    opacity: root.p
    transform: Translate { x: (1 - root.p) * 24 }

    Behavior on p { EffectsAnim { speed: "default" } }
    Component.onCompleted: root.p = 1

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
        id: top
        x: 18
        y: 18
        width: parent.width - 36
        spacing: 12

        Item {
            width: parent.width
            height: 36

            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: "Essay check"
                family: root.displayFont
                size: 22
                weight: 400
                customColor: Colors.primary
            }
            M3IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                tip: "Close (Esc)"
                onClicked: root.lens.close()
            }
        }

        Row {
            visible: root.lens.busy
            spacing: 10
            CustomCircularLoader {
                anchors.verticalCenter: parent.verticalCenter
                size: 24
                trackWidth: 3
            }
            CustomText {
                anchors.verticalCenter: parent.verticalCenter
                content: root.lens.coldStart ? "Starting the grammar checker… the first check takes about 10 s" : "Checking your writing…"
                size: 13
                customColor: Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: root.lens.error !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            content: root.lens.error
            size: 13
            customColor: Colors.error
        }

        Row {
            visible: !!root.stats
            width: parent.width
            spacing: 6

            Repeater {
                model: root.stats ? [
                    { v: root.stats.words, l: "words" },
                    { v: root.stats.sentences, l: "sentences" },
                    { v: root.stats.avgSentence, l: "per sentence" },
                    { v: root.stats.grade, l: "reading grade" }
                ] : []

                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    width: (top.width - 18) / 4
                    height: 54
                    radius: 14
                    color: Colors.surfaceContainerHigh

                    Column {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 16
                        spacing: 1
                        CustomText {
                            content: String(tile.modelData.v)
                            family: root.displayFont
                            size: 19
                            weight: 400
                            customColor: Colors.primary
                        }
                        CustomText {
                            width: parent.width
                            content: tile.modelData.l
                            size: 10
                            customColor: Colors.outline
                        }
                    }
                }
            }
        }

        Flow {
            visible: !!root.r
            width: parent.width
            spacing: 6

            WordChip {
                label: root.nErr + (root.nErr === 1 ? " mistake" : " mistakes")
                tint: Colors.error
            }
            WordChip {
                label: root.nStyle + " style"
                tint: Colors.tertiary
            }
            WordChip {
                label: root.nTip + (root.nTip === 1 ? " tip" : " tips")
                tint: Colors.outline
            }
            WordChip {
                label: root.r?.grammar === "local" ? "grammar: LanguageTool " + (root.r?.lang ?? "")
                     : root.r?.grammar === "missing" ? "grammar check not installed" : "grammar check unavailable"
                tint: root.r?.grammar === "local" ? Colors.surfaceVariantText : Colors.error
            }
        }

        CustomText {
            visible: !!root.r && root.lens.issues.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            content: "Nothing to fix. This reads cleanly."
            size: 14
            customColor: Colors.tertiary
        }
    }

    ListView {
        id: list
        anchors.top: top.bottom
        anchors.topMargin: 12
        anchors.bottom: foot.top
        anchors.bottomMargin: 12
        x: 18
        width: parent.width - 36
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: root.lens.issues
        currentIndex: root.lens.issueIndex
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

        delegate: CoachIssue {
            required property var modelData
            required property int index
            width: list.width
            issue: modelData
            selected: index === root.lens.issueIndex
            fixed: root.lens.accepted[modelData.id] !== undefined
            onPicked: root.lens.issueIndex = index
            onFixToggled: root.lens.toggleFix(modelData)
        }
    }

    ScrollFade {
        anchors.fill: list
        flickable: list
        color: Colors.surfaceContainer
        size: 18
    }

    Column {
        id: foot
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        x: 18
        width: parent.width - 36
        spacing: 10

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.lens.fixCount > 0
            width: parent.width
            height: Math.min(fixedPreview.implicitHeight, 84) + 20
            radius: 14
            color: Colors.surfaceContainerLow
            clip: true

            CustomText {
                id: fixedPreview
                x: 12
                y: 10
                width: parent.width - 24
                content: root.lens.fixedText
                wrapMode: Text.WordWrap
                maximumLineCount: 5
                elide: Text.ElideRight
                size: 12
                customColor: Colors.surfaceVariantText
            }
        }

        Row {
            visible: !!root.r
            spacing: 6

            M3Button {
                visible: root.lens.fixableErrors > 0
                size: "xsmall"
                variant: "tonal"
                icon: "spellcheck"
                label: "Fix mistakes (" + root.lens.fixableErrors + ")"
                onClicked: root.lens.fixAllErrors()
            }
            M3Button {
                size: "xsmall"
                variant: "filled"
                icon: "keyboard"
                label: "Type back"
                enabledButton: root.lens.fixCount > 0
                onClicked: root.lens.typeBack(root.lens.fixedText)
            }
            M3Button {
                size: "xsmall"
                variant: "text"
                icon: "content_copy"
                label: "Copy"
                enabledButton: !!root.r
                onClicked: root.lens.copy(root.lens.fixCount > 0 ? root.lens.fixedText : root.r.text)
            }
        }

        CustomText {
            width: parent.width
            content: "↑↓ move · F fix · A fix all mistakes · Enter types the fixed text"
            size: 11
            customColor: Colors.outline
        }
    }
}
