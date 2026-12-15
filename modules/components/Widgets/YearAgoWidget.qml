import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

WidgetHost {
    id: root
    configKey: "yearAgo"
    tile: WidgetSizes.tall
    defaultPos: Qt.point(145, 385)

    readonly property var pick: root.preview ? null : ServicePersonal.photos.pick
    readonly property string display: SettingsConfig.general?.displayFont || "Titan One"
    readonly property string when: {
        if (root.preview) return "22 Sep 2025"
        if (!root.pick) return ""
        const p = root.pick.date.split("-")
        return Qt.formatDate(new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2])), "d MMM yyyy")
    }
    readonly property int count: root.preview ? 5 : (root.pick ? root.pick.count : 0)

    WidgetCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ClippingRectangle {
                    Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                    id: frame
                    anchors.fill: parent
                    topLeftRadius: frame.width / 2
                    topRightRadius: frame.width / 2
                    bottomLeftRadius: WidgetSizes.radius - 10
                    bottomRightRadius: WidgetSizes.radius - 10
                    color: Colors.surfaceContainerHigh

                    Image {
                        anchors.fill: parent
                        source: root.pick ? root.pick.path : (root.preview ? WallpaperTheme.wallpaper : "")
                        sourceSize.width: 480
                        sourceSize.height: 480
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        visible: !root.preview && !root.pick
                        content: "photo_library"
                        iconSize: 34
                        customColor: Colors.outline
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.preview && !!root.pick
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ServicePersonal.openFile(root.pick.path)
                    }
                }

                Item {
                    visible: root.when !== ""
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -2
                    anchors.bottomMargin: -12
                    width: 60
                    height: 60

                    MaterialShapes.ShapeCanvas {
                        anchors.fill: parent
                        rotation: 14
                        roundedPolygon: ShapeLibrary.get("cookie4")
                        color: Colors.tertiary
                    }

                    Column {
                        anchors.centerIn: parent

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: root.when.split(" ")[0] ?? ""
                            family: root.display
                            renderType: Text.QtRendering
                            size: 19
                            weight: 400
                            customColor: Colors.tertiaryText
                        }

                        CustomText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            content: (root.when.split(" ")[1] ?? "").toUpperCase()
                            size: 11
                            weight: 800
                            customColor: Colors.tertiaryText
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.bottomMargin: 6
                spacing: 2

                CustomText {
                    content: "A year ago"
                    family: root.display
                    size: 22
                    weight: 400
                }
                CustomText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    size: 12
                    weight: 600
                    customColor: Colors.surfaceVariantText
                    content: root.preview || root.pick
                        ? (root.count === 1 ? "1 screenshot" : root.count + " screenshots")
                          + " · " + (root.preview ? 469 : (ServicePersonal.photos.since ?? 0)) + " since"
                        : "Nothing from this week last year"
                }
            }
        }
    }
}
