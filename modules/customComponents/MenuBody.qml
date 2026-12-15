import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property int subtitleElide: Text.ElideRight
    property string iconSource: ""
    property string heroKey: ""
    property string thumbSource: ""
    property string glyph: ""
    property var actions: []
    property Component footer: null

    signal close

    implicitWidth: 220
    implicitHeight: menuBodyCol.implicitHeight + 16

    function trigger(a) {
        if (!a || a.enabled === false)
            return
        if (a.run)
            a.run()
        if (!a.keepOpen)
            root.close()
    }

    ColumnLayout {
        id: menuBodyCol
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
        spacing: 6

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.title !== ""
            Layout.fillWidth: true
            implicitHeight: 52
            radius: 14
            color: Colors.surfaceContainerHigh

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    visible: root.thumbSource !== ""
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 36
                    radius: 8
                    clip: true
                    color: Colors.surfaceContainerHighest
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        source: root.thumbSource
                        sourceSize.width: 88
                        sourceSize.height: 72
                    }
                }

                HeroTag { key: root.heroKey !== "" ? root.heroKey : "-"; item: menuBodyIcon; target: true }
                Image {
                    id: menuBodyIcon
                    visible: root.thumbSource === "" && root.iconSource !== ""
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    source: root.iconSource
                    sourceSize.width: 96
                    sourceSize.height: 96
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }

                MaterialIconSymbol {
                    visible: root.thumbSource === "" && root.iconSource === "" && root.glyph !== ""
                    content: root.glyph
                    iconSize: 22
                    customColor: Colors.primary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    CustomText {
                        Layout.fillWidth: true
                        content: root.title
                        size: 13
                        weight: 700
                        elide: Text.ElideRight
                    }

                    CustomText {
                        Layout.fillWidth: true
                        visible: root.subtitle !== ""
                        content: root.subtitle
                        size: 11
                        customColor: Colors.outline
                        elide: root.subtitleElide
                    }
                }
            }
        }

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            visible: root.actions.length > 0
            Layout.fillWidth: true
            implicitHeight: menuBodyActions.implicitHeight
            radius: 14
            color: Colors.surfaceContainerHigh
            clip: true

            GlideHover {
                id: menuBodyGlide
                color: Qt.alpha(Colors.primary, 0.12)
                inset: 4
            }

            ColumnLayout {
                id: menuBodyActions
                anchors { left: parent.left; right: parent.right }
                spacing: 0

                Repeater {
                    model: root.actions.length

                    delegate: Item {
                        id: menuRow
                        required property int index
                        readonly property var act: root.actions[menuRow.index] ?? ({})
                        readonly property bool danger: menuRow.act.tone === "error"
                        readonly property color tint: menuRow.act.tint
                            ?? (menuRow.danger ? Colors.error : menuRow.act.tone === "primary" ? Colors.primary : Colors.outline)

                        visible: menuRow.act.visible !== false
                        Layout.fillWidth: true
                        implicitHeight: 40
                        opacity: menuRow.act.enabled === false ? 0.5 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            MaterialIconSymbol {
                                content: menuRow.act.icon ?? ""
                                iconSize: 16
                                fill: menuRow.act.fill ?? 0
                                customColor: menuRow.tint
                            }

                            CustomText {
                                Layout.fillWidth: true
                                content: menuRow.act.label ?? ""
                                size: 12
                                elide: Text.ElideRight
                                customColor: menuRow.danger ? Colors.error : Colors.surfaceText
                            }

                            Rectangle {
                                visible: (menuRow.act.badge ?? "") !== ""
                                implicitHeight: 20
                                implicitWidth: menuRowBadge.implicitWidth + 16
                                radius: 10
                                color: Qt.alpha(menuRow.tint, 0.15)

                                CustomText {
                                    id: menuRowBadge
                                    anchors.centerIn: parent
                                    content: menuRow.act.badge ?? ""
                                    size: 10
                                    customColor: menuRow.tint
                                }
                            }
                        }

                        RippleEffect {
                            anchors.fill: parent
                            radius: 10
                            glide: menuBodyGlide
                            enabled: menuRow.act.enabled !== false
                            onClicked: root.trigger(menuRow.act)
                        }
                    }
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.footer !== null
            visible: active
            sourceComponent: root.footer
        }
    }
}
