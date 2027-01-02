import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes

Item {
    id: root

    signal done

    readonly property string kind: !ServiceWeather.located ? "unset"
        : ServiceWeather.notFound ? "missing"
        : ServiceWeather.hasError ? "offline" : "loading"

    readonly property var words: {
        switch (root.kind) {
        case "unset":
            return { icon: "add_location", shape: "cookie9", title: "No location set",
                     text: "Pick a city to see its weather here.", action: "Set location" }
        case "missing":
            return { icon: "location_off", shape: "cookie9", title: "Place not found",
                     text: "Nothing matches “" + ServiceWeather.location + "”. Check the spelling or add its country.", action: "Change location" }
        case "offline":
            return { icon: "cloud_off", shape: "puffy", title: "Can't get the weather",
                     text: "Check your connection. Nebula tries again every 2 minutes.", action: "Try now" }
        }
        return { icon: "partly_cloudy_day", shape: "puffy", title: "Getting the weather", text: "This takes a few seconds.", action: "" }
    }

    implicitHeight: column.implicitHeight

    function act() {
        if (root.kind === "offline") {
            ServiceWeather.refresh()
            return
        }
        GlobalStates.showSettings(6, "location")
        GlobalStates.settingsOpen = true
        root.done()
    }

    HeroTag { key: "weatherIcon"; item: mark; target: true }

    ColumnLayout {
        id: column

        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        spacing: 0

        Item {
            id: mark

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 96
            Layout.preferredHeight: 96
            Layout.topMargin: 4

            MaterialShapes.ShapeCanvas {
                anchors.fill: parent
                roundedPolygon: root.words.shape
                color: Colors.tertiaryContainer
            }

            MaterialIconSymbol {
                anchors.centerIn: parent
                content: root.words.icon
                iconSize: 40
                fill: 1
                customColor: Colors.tertiaryContainerText
            }
        }

        CustomText {
            Layout.fillWidth: true
            Layout.topMargin: 14
            horizontalAlignment: Text.AlignHCenter
            content: root.words.title
            size: 20
            weight: 400
            family: SettingsConfig.general.displayFont ?? "Titan One"
            renderType: Text.QtRendering
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }

        CustomText {
            Layout.fillWidth: true
            Layout.topMargin: 4
            horizontalAlignment: Text.AlignHCenter
            content: root.words.text
            size: 14
            weight: 400
            lineHeight: 1.15
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            customColor: Colors.surfaceVariantText
        }

        M3Button {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 16
            Layout.bottomMargin: 4
            visible: root.words.action !== ""
            label: root.words.action
            onClicked: root.act()
        }
    }
}
