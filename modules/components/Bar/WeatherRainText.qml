import QtQuick
import qs.modules.customComponents
import qs.modules.utils

Row {
    id: rain

    property int value: 0

    spacing: 1

    MaterialIconSymbol {
        anchors.verticalCenter: parent.verticalCenter
        content: "water_drop"
        iconSize: 12
        fill: 1
        customColor: Colors.primary
    }

    CustomText {
        anchors.verticalCenter: parent.verticalCenter
        content: rain.value + "%"
        size: 12
        weight: 500
        customColor: Colors.surfaceVariantText
    }
}
