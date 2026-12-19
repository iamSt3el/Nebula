import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

CustomCard {
    id: row

    property string icon: ""
    property string label: ""
    property string sub: ""
    property string value: ""
    property bool nav: false
    property bool clickable: row.nav
    property bool section: false
    property bool accent: false
    property bool lit: false
    property bool danger: false
    default property alias trailing: trail.data
    readonly property bool hovered: hov.hovered
    readonly property alias heldDown: ripple.pressed
    signal clicked

    isCustomCard: !row.section
    padH: row.section ? 6 : 14
    padV: row.section ? 0 : 9
    color: "transparent"
    Layout.fillWidth: true
    Layout.topMargin: row.section ? 10 : 0
    Layout.bottomMargin: row.section ? 4 : 0

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: row.section ? 18 : 36
        spacing: 12

        MaterialIconSymbol {
            visible: row.icon !== "" && !row.section
            content: row.icon
            iconSize: 20
            customColor: row.danger ? Colors.error : row.lit ? Colors.secondaryContainerText : row.accent ? Colors.primary : Colors.surfaceVariantText
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 100000
            spacing: 1

            CustomText {
                Layout.fillWidth: true
                content: row.label
                size: row.section ? 12 : 14
                weight: row.section || row.accent ? 600 : 500
                elide: Text.ElideRight
                customColor: row.danger ? Colors.error : row.section || row.accent ? Colors.primary
                    : row.lit ? Colors.secondaryContainerText : Colors.surfaceText
            }

            CustomText {
                Layout.fillWidth: true
                visible: row.sub !== "" && !row.section
                content: row.sub
                size: 11
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                customColor: row.lit ? Colors.secondaryContainerText : Colors.surfaceVariantText
            }
        }

        CustomText {
            visible: row.value !== "" && !row.section
            Layout.maximumWidth: row.width * 0.42
            content: row.value
            size: 13
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignRight
            customColor: row.lit ? Colors.secondaryContainerText : Colors.surfaceVariantText
        }

        MaterialIconSymbol {
            visible: row.nav && !row.section
            content: "chevron_right"
            iconSize: 20
            customColor: row.lit ? Colors.secondaryContainerText : Colors.surfaceVariantText
        }

        RowLayout {
            id: trail
            spacing: 8
            visible: trail.children.length > 0 && !row.section
        }
    }

    Rectangle {
        Behavior on color { EffectsColorAnim { speed: "fast" } }
        parent: row
        anchors.fill: parent
        z: -2
        visible: !row.section

        HoverHandler {
            id: hov
        }
        color: row.lit ? Colors.secondaryContainer : Colors.surfaceContainerHigh
        topLeftRadius: row.topLeftRadius
        topRightRadius: row.topRightRadius
        bottomLeftRadius: row.bottomLeftRadius
        bottomRightRadius: row.bottomRightRadius
    }

    RippleEffect {
        id: ripple
        parent: row
        anchors.fill: parent
        z: -1
        visible: row.clickable && !row.section
        topLeftRadius: row.topLeftRadius
        topRightRadius: row.topRightRadius
        bottomLeftRadius: row.bottomLeftRadius
        bottomRightRadius: row.bottomRightRadius
        onClicked: row.clicked()
    }
}
