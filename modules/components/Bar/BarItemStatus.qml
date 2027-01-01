import QtQuick
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
    id: root

    property Item host: null
    property string itemId: ""
    readonly property bool plateless: BarLayout.chipHovers(root.itemId, 0, 0)
    readonly property bool shown: true

    readonly property bool showPrivacy: BarLayout.opt(root.itemId, "privacy") !== false
    readonly property bool showBattery: BarLayout.opt(root.itemId, "battery") !== false && ServiceUPower.powerLevel > 0
    readonly property bool low: ServiceUPower.powerLevel < 0.2 && !ServiceUPower.isCharging
    readonly property real iconPx: 17
    property bool lingering: false
    readonly property bool dotMoving: flow.moving

    implicitWidth: flow.lay.total + root.implicitHeight - row.height
    implicitHeight: 30
    radius: height / 2
    color: root.plateless ? Qt.alpha(Colors.surfaceContainerHigh, 0) : Colors.surfaceContainerHigh

    component Glyph: Rectangle {
        id: g
        property string icon: ""
        property string tip: ""
        property bool tipOff: false
        signal activated()
        signal wheel(real delta)
        signal middle()

        width: 26
        height: 26
        radius: 13
        color: !area.containsMouse ? Qt.alpha(BarLayout.tintHover(root.itemId), 0) : root.plateless ? BarLayout.tintHover(root.itemId) : Colors.primaryContainer
        Behavior on color { EffectsColorAnim {} }

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: g.icon
            iconSize: 17
            customColor: area.containsMouse ? Colors.primaryContainerText : Colors.surfaceText
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    g.middle()
                else
                    g.activated()
            }
            onWheel: wheel => g.wheel(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x)
        }

        CustomToolTip {
            content: g.tip
            visible: area.containsMouse && g.tip !== "" && !g.tipOff
        }
    }

    BarLane {
        id: flow
        ready: true
        lingering: root.lingering
        fixed: [privCell, midCell, battCell]
    }

    Item {
        id: row
        anchors.centerIn: parent
        anchors.alignWhenCentered: !flow.moving
        width: flow.lay.total
        height: 26

        BarLaneCell {
            id: privCell
            lane: flow
            order: 0
            height: 26
            fullW: privacy.implicitWidth + height - privacy.iconPx
            wanted: root.showPrivacy && privacy.active
            innerMoving: privacy.moving

            BarPrivacyDots {
                id: privacy
                anchors.centerIn: parent
                anchors.alignWhenCentered: !flow.moving
                iconPx: 14
                arriveT: privCell.growU
                lingering: root.lingering && privCell.pc > 0.001
            }

            MouseArea {
                id: privHov
                anchors.fill: parent
                enabled: privCell.wanted
                hoverEnabled: true
            }

            CustomToolTip {
                content: privacy.tip
                visible: privHov.containsMouse && privacy.tip !== ""
            }
        }

        BarLaneCell {
            id: midCell
            lane: flow
            order: 1
            height: 26
            fullW: glyphs.implicitWidth

            Row {
                id: glyphs
                height: 26

                Glyph {
                    id: netGlyph
                    anchors.verticalCenter: parent.verticalCenter
                    tipOff: !!root.host && root.host.panelKind === "network"
                    onActivated: if (root.host) root.host.openPanel("network", netGlyph)
                    icon: ServiceNetwork.icon
                    tip: ServiceNetwork.connectionLabel.length > 0 ? ServiceNetwork.connectionLabel : "No network"
                }

                Glyph {
                    id: btGlyph
                    anchors.verticalCenter: parent.verticalCenter
                    tipOff: !!root.host && root.host.panelKind === "bluetooth"
                    onActivated: if (root.host) root.host.openPanel("bluetooth", btGlyph)
                    icon: ServiceBluetooth.state ? "bluetooth" : "bluetooth_disabled"
                    tip: ServiceBluetooth.connectedDevices + " connected"
                }

                Glyph {
                    id: volGlyph
                    anchors.verticalCenter: parent.verticalCenter
                    tipOff: !!root.host && root.host.panelKind === "sound"
                    onActivated: if (root.host) root.host.openPanel("sound", volGlyph)
                    icon: ServicePipewire.muted ? "volume_off"
                        : ServicePipewire.volume > 0.6 ? "volume_up"
                        : ServicePipewire.volume > 0.2 ? "volume_down" : "volume_mute"
                    tip: ServicePipewire.muted ? "Muted" : "Volume " + Math.round(ServicePipewire.volume * 100) + "%"
                    onMiddle: ServicePipewire.toggleMute()
                    onWheel: d => {
                        if (d > 0)
                            ServicePipewire.incrementVolume(0.05)
                        else if (d < 0)
                            ServicePipewire.decrementVolume(0.05)
                    }
                }
            }
        }

        BarLaneCell {
            id: battCell
            lane: flow
            order: 2
            height: 26
            fullW: batt.implicitWidth + height - batt.chipHeight
            wanted: root.showBattery

            BarFillChip {
                id: batt
                anchors.centerIn: parent
                anchors.alignWhenCentered: battCell.growU === 1
                width: batt.implicitWidth * battCell.growU
                height: Math.min(batt.chipHeight, width)
                grow: battCell.growU
                inkT: battCell.fade
                value: ServiceUPower.powerLevel
                icon: ServiceUPower.isCharging ? "bolt" : ""
                label: Math.round(ServiceUPower.powerLevel * 100) + ""
                widthTemplate: "100"
                iconPx: 11
                labelPx: 10
                chipHeight: 16
                minWidth: 38
                trackColor: root.low ? Colors.errorContainer : Colors.surfaceContainerHighest
                fillColor: root.low ? Colors.error : Colors.primary
                ink: root.low ? Colors.errorContainerText : Colors.surfaceText
                fillInk: root.low ? Colors.errorText : Colors.primaryText
            }

            MouseArea {
                id: battHov
                anchors.fill: parent
                enabled: battCell.wanted
                hoverEnabled: true
            }

            CustomToolTip {
                content: (ServiceUPower.isCharging ? "Charging · " : "")
                       + Math.round(ServiceUPower.powerLevel * 100) + "%"
                visible: battHov.containsMouse
            }
        }
    }
}
