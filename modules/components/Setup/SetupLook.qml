import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    readonly property string folder: (SettingsConfig.general.wallpaperDir ?? (root.setup.home + "/wallpaper")).replace(/^~/, root.setup.home)
    readonly property bool useStarter: userWalls.status === FolderListModel.Ready && userWalls.count === 0

    title: "Look"
    note: root.useStarter ? "Starter wallpapers" : ""

    FolderListModel {
        id: userWalls
        folder: "file://" + root.folder
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
        showDirs: false
        sortField: FolderListModel.Time
    }

    FolderListModel {
        id: starterWalls
        folder: "file://" + root.setup.shellDir + "/assets/wallpapers"
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        showDirs: false
    }

    readonly property var model: root.useStarter ? starterWalls : userWalls
    readonly property int modelCount: root.model.count

    onModelCountChanged: root.pickDefault()
    Connections {
        target: root.setup
        function onLookReadyChanged() { root.pickDefault() }
    }

    function pickDefault() {
        if (!root.setup.lookReady || root.setup.wallpaper !== "" || root.modelCount === 0)
            return
        let pick = root.model.get(0, "filePath")
        for (let i = 0; i < root.modelCount; i++) {
            if (root.model.get(i, "fileName") === "nebula-default.jpg")
                pick = root.model.get(i, "filePath")
        }
        root.setup.wallpaper = pick
        root.setup.startWallpaper = root.setup.installMode ? "" : pick
    }

    ListView {
        id: strip

        Layout.fillWidth: true
        Layout.preferredHeight: 62
        Layout.topMargin: 4
        orientation: ListView.Horizontal
        spacing: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.model

        delegate: Item {
            id: thumb

            required property string filePath
            required property string fileName
            readonly property bool picked: root.setup.wallpaper === thumb.filePath

            width: 100
            height: 62

            Rectangle {
                anchors.fill: parent
                radius: thumb.picked ? 16 : 10
                color: "transparent"
                border.width: thumb.picked ? 2 : 0
                border.color: Colors.primary

                Behavior on radius {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            RoundedImage {
                anchors.fill: parent
                anchors.margins: thumb.picked ? 4 : 1
                radius: thumb.picked ? 12 : 9
                source: "file://" + thumb.filePath
                sourceSize: Qt.size(200, 124)
                asynchronous: true
            }

            RippleEffect {
                anchors.fill: parent
                radius: 10
                onClicked: root.setup.wallpaper = thumb.filePath
            }
        }

        WheelHandler {
            orientation: Qt.Vertical
            onWheel: event => strip.flick(event.angleDelta.y * 8, 0)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 10

        M3ButtonGroup {
            Layout.preferredHeight: 34
            height: 34
            textSize: 13
            iconSize: 16
            model: [{ value: "dark", label: "Dark", icon: "dark_mode" }, { value: "light", label: "Light", icon: "light_mode" }]
            activeCheck: v => root.setup.mode === v
            onSegmentClicked: v => root.setup.mode = v
        }

        Item { Layout.fillWidth: true }
    }

    Flow {
        Layout.fillWidth: true
        Layout.topMargin: 8
        Layout.bottomMargin: 2
        spacing: 6

        Repeater {
            model: root.setup.tones

            SetupChip {
                required property var modelData

                icon: modelData.icon
                label: modelData.label
                selected: root.setup.scheme === modelData.value
                onClicked: root.setup.scheme = modelData.value
            }
        }
    }
}
