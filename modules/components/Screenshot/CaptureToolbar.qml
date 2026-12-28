import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Rectangle {
    id: root

    required property var picker
    property bool compact: false
    property bool hasArea: false
    property bool shown: false
    property string measure: ""

    readonly property bool shot: root.picker.kind === "shot"
    readonly property bool rec: root.picker.kind === "rec"
    readonly property bool area: root.picker.target === "area"

    width: row.implicitWidth + (root.compact ? 40 : 20)
    height: 56
    radius: 28
    color: Colors.surfaceContainer
    clip: true
    opacity: root.shown ? 1 : 0
    visible: opacity > 0

    Behavior on width { SpatialAnim { speed: "fast" } }
    Behavior on opacity { NumberAnimation { duration: 80 } }
    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) root.picker.cancel() }
    }

    Row {
        id: row
        anchors.centerIn: parent
        height: 40
        spacing: 8

        Item {
            visible: label.content !== ""
            width: label.implicitWidth + (root.compact ? 0 : 20)
            height: parent.height

            CustomText {
                id: label
                anchors.centerIn: parent
                content: root.measure !== "" && root.area ? root.measure
                       : root.compact ? ""
                       : root.area ? "Drag over the part you want"
                       : root.picker.target === "window" ? "Click a window" : "Click a screen"
                size: 15
                weight: root.measure !== "" && root.area ? 700 : 500
                font.features: { "tnum": 1 }
            }
        }

        M3ButtonGroup {
            visible: !root.compact
            height: 40
            iconSize: 18
            textSize: 13
            model: [
                { value: "area", label: "Area", icon: "select" },
                { value: "window", label: "Window", icon: "select_window" },
                { value: "screen", label: "Screen", icon: "monitor" }
            ]
            activeCheck: v => v === root.picker.target
            activeColor: Colors.secondaryContainer
            activeTextColor: Colors.surfaceText
            onSegmentClicked: v => root.picker.target = v
        }

        M3Button {
            id: delay
            visible: !root.compact && root.shot && !root.picker.frozen
            variant: "text"
            icon: ServiceTools.captureDelay > 0 ? "timer" : "timer_off"
            label: ServiceTools.captureDelay > 0 ? ServiceTools.captureDelay + "s" : ""
            toggled: ServiceTools.captureDelay > 0
            onClicked: ServiceTools.cycleDelay()
            HoverHandler { id: delayHover }
            CustomToolTip {
                visible: delayHover.hovered
                content: ServiceTools.captureDelay > 0 ? "Wait " + ServiceTools.captureDelay + " seconds" : "No delay"
            }
        }

        M3Button {
            visible: !root.compact && root.rec
            variant: "text"
            icon: ServiceTools.audioIcon
            toggled: ServiceTools.audioMode !== "off"
            onClicked: ServiceTools.cycleAudio()
            HoverHandler { id: audioHover }
            CustomToolTip { visible: audioHover.hovered; content: ServiceTools.audioTip }
        }

        M3Button {
            visible: !root.compact && root.shot && root.area && root.hasArea
            variant: "text"
            icon: "text_fields"
            onClicked: root.picker.copyText()
            HoverHandler { id: textHover }
            CustomToolTip { visible: textHover.hovered; content: "Copy the text" }
        }

        M3Button {
            visible: !root.compact
            variant: "text"
            icon: "close"
            onClicked: root.picker.cancel()
            HoverHandler { id: closeHover }
            CustomToolTip { visible: closeHover.hovered; content: "Cancel" }
        }

        M3Button {
            visible: !root.compact && root.area && root.hasArea
            icon: root.rec ? "fiber_manual_record" : root.shot ? "photo_camera" : "text_fields"
            iconFill: 1
            label: root.rec ? "Record" : root.shot ? "Capture" : "Copy text"
            onClicked: root.picker.takeNow()
        }
    }
}
