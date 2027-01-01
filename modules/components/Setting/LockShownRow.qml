import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

StageRow {
    id: row

    property var parts: []
    property var present: []
    property var checked: key => true
    signal toggled(string key, bool on)

    Row {
        height: 34

        Repeater {
            model: row.parts

            Item {
                id: chip
                required property var modelData
                required property int index
                readonly property int place: row.present.indexOf(chip.modelData.key)
                readonly property bool here: chip.place >= 0
                readonly property bool on: row.checked(chip.modelData.key)
                readonly property bool isFirst: chip.place === 0
                readonly property bool isLast: chip.place === row.present.length - 1
                readonly property real full: chipRow.implicitWidth + 26
                property real fold: chip.here ? 1 : 0

                Behavior on fold { SpatialAnim {} }

                width: Math.max(0, chip.fold * (chip.full + (chip.isLast ? 0 : 3)))
                height: 34
                visible: chip.fold > 0.01
                enabled: chip.here
                opacity: Math.max(0, Math.min(1, chip.fold * 1.6 - 0.6))

                Rectangle {
                    id: plate
                    readonly property real inner: chip.on ? 17 : area.pressed ? 5 : 9
                    width: Math.min(chip.width, chip.full)
                    height: parent.height
                    clip: chip.fold < 0.999
                    color: chip.on ? Colors.secondaryContainer : Colors.surfaceContainerHighest
                    topLeftRadius: chip.isFirst ? 17 : plate.inner
                    bottomLeftRadius: chip.isFirst ? 17 : plate.inner
                    topRightRadius: chip.isLast ? 17 : plate.inner
                    bottomRightRadius: chip.isLast ? 17 : plate.inner

                    Behavior on color { EffectsColorAnim { speed: "fast" } }
                    Behavior on topLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomLeftRadius { SpatialAnim { speed: "fast" } }
                    Behavior on topRightRadius { SpatialAnim { speed: "fast" } }
                    Behavior on bottomRightRadius { SpatialAnim { speed: "fast" } }

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 7

                        MaterialIconSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            content: chip.modelData.icon
                            iconSize: 17
                            fill: chip.on ? 1 : 0
                            customColor: chip.on ? Colors.secondaryContainerText : Colors.outline
                            Behavior on fill { EffectsAnim {} }
                        }

                        CustomText {
                            anchors.verticalCenter: parent.verticalCenter
                            content: chip.modelData.label
                            size: 13
                            customColor: chip.on ? Colors.secondaryContainerText : Colors.outline
                        }
                    }

                    RippleEffect {
                        id: area
                        anchors.fill: parent
                        topLeftRadius: plate.topLeftRadius
                        topRightRadius: plate.topRightRadius
                        bottomLeftRadius: plate.bottomLeftRadius
                        bottomRightRadius: plate.bottomRightRadius
                        onClicked: row.toggled(chip.modelData.key, !chip.on)
                    }
                }

                CustomToolTip {
                    content: chip.modelData.blurb
                    visible: area.containsMouse && !area.pressed
                }
            }
        }
    }
}
