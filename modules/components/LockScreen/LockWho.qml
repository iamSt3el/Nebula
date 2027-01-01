import QtQuick
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Row {
    id: root

    property real u: 1
    property bool greeter: false
    property bool preview: false
    property var cfg: LockSession.cfg
    property real box: 78

    spacing: 18 * root.u

    LockShapeImage {
        anchors.verticalCenter: parent.verticalCenter
        width: root.box * root.u
        height: root.box * root.u
        visible: root.cfg.showAvatar !== false
        source: SettingsConfig.general.profile ?? ""
        shapeName: "cookie12"
        fallbackColor: Colors.tertiaryContainer
        fallbackIconColor: Colors.tertiaryContainerText
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        CustomText {
            content: LockSession.user
            size: Math.round(26 * root.u)
            weight: 600
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
        }
        CustomText {
            content: root.greeter ? "Sign in to continue" : LockSession.greeting
            size: Math.round(19 * root.u)
            weight: 400
            customColor: Colors.surfaceVariantText
        }
    }
}
