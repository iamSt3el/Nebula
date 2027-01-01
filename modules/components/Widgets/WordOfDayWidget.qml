import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

WidgetHost {
    id: root
    configKey: "wordOfDay"
    tile: WidgetSizes.wide
    defaultPos: Qt.point(140, 560)

    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property real pad: WidgetSizes.padFor(root.width)
    readonly property bool tall: root.height / root.k > WidgetSizes.span(2) + 1

    readonly property var sample: ({
        word: "articulate", ipa: "/ɑːˈtɪk.jə.lət/", pos: "adjective",
        def: "Able to express thoughts and feelings easily and clearly.",
        ex: "She gave an articulate answer to a difficult question."
    })
    readonly property var w: root.preview ? root.sample : ServiceWords.wotd
    readonly property bool saved: !root.preview && ServiceWords.wotdSaved
    readonly property int dueCount: root.preview ? 3 : ServiceWords.due.length

    Component.onCompleted: if (!root.preview) ServiceWords.retain()
    Component.onDestruction: if (!root.preview) ServiceWords.release()

    WidgetCard {
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            enabled: !root.preview && !!root.w
            cursorShape: Qt.PointingHandCursor
            onClicked: ServiceWords.openJournal(root.w.word)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.pad
            spacing: root.px(6)
            visible: !!root.w

            RowLayout {
                Layout.fillWidth: true
                visible: root.tall
                spacing: root.px(6)

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    implicitWidth: tag.implicitWidth + root.px(16)
                    implicitHeight: root.px(22)
                    radius: root.px(11)
                    color: Colors.primaryContainer

                    CustomText {
                        id: tag
                        anchors.centerIn: parent
                        content: "WORD OF THE DAY"
                        size: root.px(10)
                        weight: 800
                        font.letterSpacing: 0.4
                        customColor: Colors.primaryContainerText
                    }
                }

                Item { Layout.fillWidth: true }

                CustomText {
                    visible: !root.compact
                    content: Qt.formatDate(new Date(), "ddd d MMM")
                    size: root.px(11)
                    weight: 500
                    customColor: Colors.surfaceVariantText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(8)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.px(2)

                    CustomText {
                        Layout.fillWidth: true
                        content: root.w?.word ?? ""
                        family: root.display
                        size: root.px(root.compact ? 22 : root.width / root.k > 400 ? 34 : 28)
                        weight: 400
                        customColor: Colors.primary
                    }
                    CustomText {
                        Layout.fillWidth: true
                        content: [root.w?.ipa ?? "", root.compact ? "" : root.w?.pos ?? ""].filter(x => x !== "").join("  ·  ")
                        size: root.px(12)
                        customColor: Colors.surfaceVariantText
                    }
                }

                M3IconButton {

                    visible: !root.compact || root.rows > 2
                    Layout.alignment: Qt.AlignTop
                    icon: "volume_up"
                    iconSize: root.px(22)
                    iconFill: 1
                    tip: "Say it"
                    onClicked: if (!root.preview) ServiceWords.speak(root.w.word)
                }
            }

            CustomText {
                Layout.fillWidth: true
                Layout.fillHeight: !exampleText.visible
                verticalAlignment: Text.AlignTop
                content: root.w?.def ?? ""
                wrapMode: Text.WordWrap
                maximumLineCount: root.tall || root.compact ? 3 : 2
                elide: Text.ElideRight
                size: root.px(13)
            }

            CustomText {
                id: exampleText
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: Text.AlignTop
                visible: root.tall && (root.w?.ex ?? "") !== ""
                content: "“" + (root.w?.ex ?? "") + "”"
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.italic: true
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.px(6)

                M3Button {
                    size: root.k > 1.5 ? "small" : "xsmall"
                    variant: root.saved ? "tonal" : "filled"
                    icon: root.saved ? "bookmark_added" : "bookmark_add"
                    iconFill: 1
                    label: root.saved ? (root.compact ? "Saved" : "In your journal") : "Save"
                    onClicked: if (!root.preview) ServiceWords.saveWotd()
                }

                Item { Layout.fillWidth: true }

                M3Button {
                    size: root.k > 1.5 ? "small" : "xsmall"
                    variant: "text"
                    icon: "menu_book"
                    label: root.compact ? (root.dueCount > 0 ? String(root.dueCount) : "") : root.dueCount > 0 ? root.dueCount + " to review" : "Journal"
                    onClicked: if (!root.preview) ServiceWords.openJournal("")
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            visible: !root.w
            spacing: root.px(6)

            MaterialIconSymbol {
                Layout.alignment: Qt.AlignHCenter
                content: ServiceWords.wotdLoading ? "hourglass_top" : "wifi_off"
                iconSize: root.px(22)
                customColor: Colors.surfaceVariantText
            }
            CustomText {
                Layout.alignment: Qt.AlignHCenter
                content: ServiceWords.wotdLoading ? "Finding today’s word…" : "Word of the day needs a connection"
                size: root.px(12)
                customColor: Colors.surfaceVariantText
            }
        }
    }
}
