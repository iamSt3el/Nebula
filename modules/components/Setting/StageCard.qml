import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Rectangle {
    id: card

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string target: ""
    property int more: 0
    property bool first: false
    property bool switchable: false
    property bool switchEnabled: true
    property bool checked: false
    property bool open: !card.switchable || card.checked
    property bool tonal: card.switchable && card.checked
    readonly property bool clickable: card.target !== "" || card.switchable
    readonly property bool hasBody: body.implicitHeight > 0
    readonly property bool isStageCard: true
    readonly property Item morphTitle: titleText
    property alias controls: controlRow.data
    default property alias content: body.data

    signal toggled(bool on)
    signal opening()

    readonly property Item pageGlide: {
        let p = card.parent
        while (p && p.stageGlide === undefined)
            p = p.parent
        return p ? p.stageGlide : null
    }

    function stageView() {
        let p = card.parent
        while (p && !p.isStageView)
            p = p.parent
        return p
    }

    function activate() {
        if (card.target !== "") {
            card.opening()
            const v = card.stageView()
            if (v)
                v.push(card.target, card)
        } else if (card.switchable && card.switchEnabled) {
            card.toggled(!card.checked)
        }
    }

    property bool settled: false
    property real openT: card.open ? 1 : 0
    readonly property real fold: Math.max(0, card.openT)

    Behavior on openT {
        enabled: card.settled
        SpatialAnim {}
    }

    Component.onCompleted: card.settled = true

    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    Layout.fillWidth: true
    Layout.topMargin: card.first ? 0 : 7
    implicitHeight: header.height + (card.hasBody ? Math.round(card.fold * (body.implicitHeight + 12)) : 0)
    radius: 28
    color: Colors.surfaceContainer

    RippleEffect {
        id: headRipple
        width: card.width
        height: header.height
        visible: card.clickable
        radius: 28
        bottomLeftRadius: card.hasBody && card.fold > 0.5 ? 18 : 28
        bottomRightRadius: headRipple.bottomLeftRadius
        glide: card.clickable ? card.pageGlide : null
        onClicked: card.activate()
    }

    RowLayout {
        id: header
        x: 14
        width: card.width - 40
        height: 72
        spacing: 14

        Rectangle {
            Behavior on color { EffectsColorAnim { speed: "fast" } }
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            radius: 16
            color: card.tonal ? Colors.primary : Colors.surfaceContainerHighest

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: card.icon
                iconSize: 24
                fill: 1
                customColor: card.tonal ? Colors.primaryText : Colors.primary
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            CustomText {
                id: titleText
                Layout.fillWidth: true
                content: card.title
                size: 16
                weight: 600
                elide: Text.ElideRight
            }

            CustomText {
                Layout.fillWidth: true
                visible: card.subtitle !== ""
                content: card.subtitle
                size: 12
                elide: Text.ElideRight
                customColor: Colors.outline
            }
        }

        RowLayout {
            visible: card.target !== ""
            spacing: 2
            Layout.rightMargin: controlRow.visible || card.switchable ? -4 : -5

            CustomText {
                content: card.more > 0 ? card.more + " more" : "More"
                size: 13
                weight: 600
                customColor: Colors.primary
            }

            MaterialIconSymbol {
                content: "chevron_right"
                iconSize: 20
                customColor: Colors.primary
            }
        }

        RowLayout {
            id: controlRow
            visible: controlRow.children.length > 0
            spacing: 8
        }

        CustomToogle {
            visible: card.switchable
            enabled: card.switchEnabled
            opacity: card.switchEnabled ? 1 : 0.38
            isToggleOn: card.checked
            onToggled: state => card.toggled(state)
        }
    }

    Item {
        x: 12
        y: header.height
        width: card.width - 24
        height: Math.max(0, card.height - header.height - 12 * card.fold)
        clip: card.fold < 0.999
        enabled: card.open
        opacity: Math.min(1, card.fold)

        ColumnLayout {
            id: body
            readonly property bool stageDense: true
            readonly property bool stageCardBody: true
            width: parent.width
            spacing: 3
        }
    }
}
