import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.customComponents

SetupSection {
    id: root

    required property SetupState setup

    title: "Features"
    note: root.setup.featuresOn + " on · change any time in Settings"

    Flow {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 2
        spacing: 6

        Repeater {
            model: root.setup.featureList

            SetupChip {
                required property var modelData

                icon: modelData.icon
                label: modelData.name
                selected: !!root.setup.feats[modelData.id]
                onClicked: root.setup.setFeature(modelData.id, !root.setup.feats[modelData.id])
            }
        }
    }
}
