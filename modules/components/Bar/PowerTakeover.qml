pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

Item {
    id: root

    implicitHeight: 296

    property var apps: []
    property string chosen: ""
    property string queued: ""
    property bool asking: false
    property real grow: 0
    readonly property bool busy: root.asking
    readonly property Item heroItem: tiles.count > 4 ? tiles.itemAt(root.chosen !== "" ? root.actions.findIndex(a => a.id === root.chosen) : 4) : null
    readonly property real unit: root.width / 324

    signal picked(string action)

    readonly property var actions: [
        { id: "lock", icon: "lock", label: "Lock", detail: "Keeps running", key: "L", shape: "", box: [0, 0, 159, 142] },
        { id: "sleep", icon: "bedtime", label: "Sleep", detail: "Back in a moment", key: "S", shape: "", box: [165, 0, 159, 142] },
        { id: "logout", icon: "logout", label: "Log out", detail: "", key: "E", shape: "cookie4", box: [0, 148, 104, 148] },
        { id: "restart", icon: "restart_alt", label: "Restart", detail: "", key: "R", shape: "softBurst", box: [110, 148, 104, 148] },
        { id: "shutdown", icon: "power_settings_new", label: "Shut down", detail: "", key: "P", shape: "cookie9", box: [220, 148, 104, 148] }
    ]

    function toneOf(id) {
        switch (id) {
        case "lock": return Colors.primaryContainer
        case "sleep": return Colors.secondaryContainer
        case "restart": return Colors.tertiary
        case "shutdown": return Colors.error
        }
        return Colors.surfaceContainerHigh
    }

    function inkOf(id) {
        switch (id) {
        case "lock": return Colors.primaryContainerText
        case "sleep": return Colors.secondaryContainerText
        case "restart": return Colors.tertiaryText
        case "shutdown": return Colors.errorText
        }
        return Colors.surfaceText
    }

    function press(action) {
        const a = root.actions.find(x => x.id === action)
        if (!a || a.shape === "") {
            root.picked(action)
            return
        }
        if (root.chosen !== "" && root.chosen !== action) {
            root.queued = action
            root.back()
            return
        }
        root.queued = ""
        root.chosen = action
        root.asking = true
        growAnim.glide(1)
    }

    function confirm() {
        if (root.asking)
            root.picked(root.chosen)
    }

    function back() {
        root.asking = false
        growAnim.glide(0)
    }

    function clear() {
        growAnim.stop()
        root.queued = ""
        root.asking = false
        root.grow = 0
        root.chosen = ""
    }

    function landed() {
        if (root.grow > 0.001 || root.asking)
            return
        const next = root.queued
        root.chosen = ""
        root.queued = ""
        if (next !== "")
            root.press(next)
    }

    SpatialAnim {
        id: growAnim
        target: root
        property: "grow"

        function glide(to) {
            growAnim.stop()
            growAnim.to = to
            growAnim.start()
        }

        onFinished: root.landed()
    }

    Repeater {
        id: tiles
        model: root.actions.length

        delegate: Rectangle {
            id: tile

            required property int index
            readonly property var info: root.actions[tile.index]
            readonly property bool mine: root.chosen === tile.info.id
            readonly property bool away: root.chosen !== "" && !tile.mine
            readonly property color ink: root.inkOf(tile.info.id)
            readonly property color tone: root.toneOf(tile.info.id)
            readonly property var home: tile.info.box
            readonly property var goal: tile.mine ? [0, 0, 324, 296]
                : tile.away ? [tile.home[0] + tile.home[2] / 4, tile.home[1] > 0 ? tile.home[1] + tile.home[3] / 2 : 0,
                               tile.home[2] / 2, tile.home[3] / 2]
                : tile.home

            function at(i) {
                return tile.home[i] + (tile.goal[i] - tile.home[i]) * root.grow
            }

            x: Math.round(tile.at(0) * root.unit)
            y: Math.round(tile.at(1))
            z: tile.mine ? 1 : 0
            width: Math.max(1, Math.round(tile.at(2) * root.unit))
            height: Math.max(1, Math.round(tile.at(3)))
            property real corner: area.pressed ? 18 : 28
            Behavior on corner { SpatialAnim { speed: "fast" } }
            radius: tile.corner + (tile.mine ? 4 * root.grow : 0)
            clip: true
            opacity: tile.away ? Math.max(0, Math.min(1, 1 - root.grow * 2.5)) : 1
            visible: tile.opacity > 0
            color: area.containsMouse && !tile.mine ? Qt.tint(tile.tone, Qt.alpha(tile.ink, 0.08)) : tile.tone
            Behavior on color { EffectsColorAnim { speed: "fast" } }

            Item {
                anchors.fill: parent
                opacity: tile.mine ? Math.max(0, Math.min(1, 1 - root.grow * 4)) : 1

                MaterialIconSymbol {
                    x: 16
                    y: 16
                    content: tile.info.icon
                    iconSize: 28
                    fill: 1
                    customColor: tile.ink
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    width: 24
                    height: 24
                    radius: 8
                    color: Qt.alpha(tile.ink, 0.14)

                    CustomText {
                        anchors.centerIn: parent
                        content: tile.info.key
                        size: 12
                        weight: 700
                        customColor: tile.ink
                    }
                }

                Column {
                    x: 16
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 16
                    width: parent.width - 24

                    CustomText {
                        width: parent.width
                        content: tile.info.label
                        size: 16
                        weight: 600
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        customColor: tile.ink
                    }
                    CustomText {
                        visible: tile.info.detail !== ""
                        width: parent.width
                        content: tile.info.detail
                        size: 13
                        weight: 400
                        customColor: tile.ink
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.chosen === ""
                cursorShape: Qt.PointingHandCursor
                onClicked: root.press(tile.info.id)
            }

            Loader {
                active: tile.info.shape !== "" && tile.mine
                visible: active
                width: root.width
                height: root.height
                opacity: Math.max(0, Math.min(1, (root.grow - 0.3) * 2.5))
                enabled: root.asking

                sourceComponent: ColumnLayout {
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 20
                        Layout.leftMargin: 20
                        Layout.rightMargin: 20
                        spacing: 14

                        Item {
                            implicitWidth: 66
                            implicitHeight: 66

                            MaterialShapes.ShapeCanvas {
                                anchors.fill: parent
                                roundedPolygon: tile.info.shape
                                color: tile.ink
                            }
                            MaterialIconSymbol {
                                anchors.centerIn: parent
                                content: tile.info.icon
                                iconSize: 30
                                fill: 1
                                customColor: tile.tone
                            }
                        }
                        CustomText {
                            Layout.fillWidth: true
                            content: tile.info.label + "?"
                            family: SettingsConfig.general?.displayFont || "Titan One"
                            renderType: Text.QtRendering
                            size: 30
                            weight: 400
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 16
                            customColor: tile.ink
                        }
                    }

                    CustomText {
                        Layout.leftMargin: 20
                        Layout.topMargin: 10
                        Layout.bottomMargin: 6
                        content: root.apps.length === 0 ? "No apps are open"
                            : root.apps.length === 1 ? "1 app will close" : root.apps.length + " apps will close"
                        size: 14
                        weight: 400
                        customColor: tile.ink
                    }

                    PowerAppRows {
                        Layout.fillWidth: true
                        Layout.leftMargin: 20
                        Layout.rightMargin: 20
                        apps: root.apps
                        ink: tile.ink
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 20
                        Layout.rightMargin: 20
                        Layout.bottomMargin: 20
                        spacing: 6

                        PowerAskButton {
                            label: "Not now"
                            tone: Qt.tint(tile.tone, Qt.alpha(tile.ink, 0.13))
                            ink: tile.ink
                            onClicked: root.back()
                        }
                        PowerAskButton {
                            label: tile.info.label
                            tone: tile.ink
                            ink: tile.tone
                            onClicked: root.confirm()
                        }
                    }
                }
            }
        }
    }
}
