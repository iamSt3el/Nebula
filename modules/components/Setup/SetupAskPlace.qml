import QtQuick
import Quickshell.Io
import qs.modules.utils
import qs.modules.customComponents

SetupPage {
    id: root

    required property SetupState setup

    property var matches: []
    property string answered: ""
    property bool failed: false
    property bool takeFirst: false
    readonly property string typed: field.text.trim()
    readonly property bool current: !finder.running && !pause.running && root.answered === root.typed
    readonly property var rows: root.failed && root.current && root.typed !== ""
        ? [{ name: root.typed, where: "Use it as typed", location: root.typed }]
        : root.answered === "" && root.typed !== "" ? [] : root.matches
    readonly property string note: root.typed === "" ? (root.rows.length > 0 ? "From your time zone" : "")
        : !root.current ? (root.rows.length > 0 ? "" : "Looking it up")
        : root.failed ? "Couldn't look this up. Nebula checks it again later."
        : root.rows.length === 0 ? "Nothing matches “" + root.typed + "”. Check the spelling or add its country." : ""

    signal picked(string location)

    onShownChanged: {
        if (!root.shown)
            return
        if (field.text === "")
            field.text = root.setup.place
        root.search()
    }

    function pickFirst() {
        root.takeFirst = false
        if (root.shown && !root.failed && root.matches.length > 0)
            root.picked(root.matches[0].location)
    }

    function search() {
        pause.stop()
        if (finder.running)
            return
        finder.asked = root.typed
        finder.command = [root.setup.cli, "weather", "find", root.typed]
        finder.running = true
    }

    Timer {
        id: pause
        interval: 350
        onTriggered: root.search()
    }

    Process {
        id: finder

        property string asked: ""

        onRunningChanged: if (!finder.running && root.shown && finder.asked !== root.typed) root.search()

        stdout: StdioCollector {
            onStreamFinished: {
                if (finder.asked !== root.typed)
                    return
                let list = null
                try {
                    list = JSON.parse(text)
                } catch (e) {
                    list = null
                }
                root.failed = list === null
                root.matches = list ?? []
                root.answered = finder.asked
                if (root.takeFirst)
                    root.pickFirst()
            }
        }
    }

    CustomText {
        id: title
        content: "Where is the weather for?"
        size: 22
        weight: 600
    }

    SetupField {
        id: field

        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            topMargin: 16
        }
        height: 56
        icon: "search"
        hint: "City, or coordinates like 51.5, -0.1"
        secret: false
        wanted: root.shown
        editable: root.shown
        onEdited: {
            root.takeFirst = false
            pause.restart()
        }
        onAccepted: {
            if (root.typed === "")
                return
            root.takeFirst = true
            if (root.current)
                root.pickFirst()
            else
                root.search()
        }
    }

    CustomText {
        id: says

        anchors {
            left: parent.left
            right: parent.right
            top: field.bottom
            topMargin: 14
        }
        visible: root.note !== ""
        content: root.note
        size: 14
        weight: 400
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        customColor: Colors.surfaceVariantText
    }

    Column {
        id: list

        anchors {
            left: parent.left
            right: parent.right
            top: says.visible ? says.bottom : field.bottom
            topMargin: says.visible ? 8 : 14
        }
        spacing: 3

        Repeater {
            model: root.rows.length

            Rectangle {
                id: line

                required property int index
                readonly property var place: root.rows[line.index] ?? ({ name: "", where: "", location: "" })

                width: list.width
                height: 54
                topLeftRadius: line.index === 0 ? 20 : 5
                topRightRadius: topLeftRadius
                bottomLeftRadius: line.index === root.rows.length - 1 ? 20 : 5
                bottomRightRadius: bottomLeftRadius
                color: Colors.surfaceContainerHighest

                Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }

                MaterialIconSymbol {
                    id: pin

                    anchors {
                        left: parent.left
                        leftMargin: 18
                        verticalCenter: parent.verticalCenter
                    }
                    content: "location_on"
                    iconSize: 24
                    customColor: Colors.primary
                }

                Column {
                    anchors {
                        left: pin.right
                        leftMargin: 14
                        right: parent.right
                        rightMargin: 18
                        verticalCenter: parent.verticalCenter
                    }

                    CustomText {
                        width: parent.width
                        content: line.place.name
                        size: 16
                        weight: 500
                    }

                    CustomText {
                        width: parent.width
                        visible: line.place.where !== ""
                        content: line.place.where
                        size: 13
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }

                RippleEffect {
                    anchors.fill: parent
                    radius: 20
                    onClicked: root.picked(line.place.location)
                }
            }
        }
    }

    M3Button {
        anchors {
            left: parent.left
            leftMargin: -12
            bottom: parent.bottom
            bottomMargin: -8
        }
        variant: "text"
        label: root.setup.place !== "" ? "No location" : "Not now"
        onClicked: root.picked("")
    }
}
