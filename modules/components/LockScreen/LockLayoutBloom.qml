pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Nebula
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/shape-library.js" as ShapeLibrary

Item {
    id: root

    property var context: null
    property bool preview: false
    property bool exiting: false
    property bool greeter: false
    property var cfg: LockSession.cfg

    readonly property Item authField: auth
    readonly property bool _animated: !root.preview
    readonly property real u: Math.min(root.width / 1920, root.height / 1080)
    readonly property string _family: SettingsConfig.general.defaultFont ?? "Rubik"
    readonly property bool _music: root.cfg.showMusic !== false && !root.greeter && ServiceMusic.activePlayer !== null
    readonly property var digitShapes: ["cookie12", "clover4", "sunny", "flower", "cookie4",
                                        "softBurst", "cookie6", "cookie7", "clover8", "cookie9"]
    readonly property var chipShapes: ["cookie9", "clover4", "sunny", "flower"]
    readonly property string digits: LockSession.hourPad + LockSession.minute

    LockStatusModel { id: status }

    LockTimeline {
        id: tl
        animated: root._animated
        exiting: root.exiting
    }

    component Digit: LockPart {
        id: dg
        required property int index
        readonly property string value: root.digits.charAt(dg.index)
        readonly property int _back: (3 - dg.index) * 50
        line: tl
        width: 268 * root.u
        height: 268 * root.u
        fromScale: 0.35
        fromRotation: -25
        exitScale: 0.35
        exitRotation: 25
        at: 140 + dg.index * 70
        dur: 540
        curve: tl.spring
        outAt: dg._back + 60
        outDur: 340
        fade: 4

        ShapePainter {
            id: face
            anchors.fill: parent
            textureSize: Qt.size(Math.ceil(width), Math.ceil(height))
            stretchToFill: true
            fromShape: "circle"
            toShape: root.digitShapes[parseInt(dg.value) || 0]
            progress: tl.span(dg.at + 80, 520, tl.standard, dg._back, 300, tl.standard)
            color: dg.index < 2 ? Colors.primary : Colors.primaryContainer

            RotationAnimation on rotation {
                running: root._animated && !root.exiting
                from: dg.index % 2 === 0 ? 0 : 360
                to: dg.index % 2 === 0 ? 360 : 0
                duration: 90000 + dg.index * 7000
                loops: Animation.Infinite
            }
        }

        Text {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            anchors.centerIn: parent
            opacity: tl.span(dg.at + 220, 260, tl.standard, dg._back, 120)
            text: dg.value
            color: dg.index < 2 ? Colors.primaryText : Colors.primaryContainerText
            font.family: root._family
            font.pixelSize: Math.round(176 * root.u)
            font.weight: 700
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
        }
    }

    LockPart {
        line: tl
        anchors.horizontalCenter: parent.horizontalCenter
        y: 64 * root.u
        at: 420
        dur: 420
        dy: -16 * root.u

        CustomText {
            content: root.greeter ? "Sign in, " + LockSession.user : LockSession.greeting + ", " + LockSession.user
            size: Math.round(30 * root.u)
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            weight: 500
            customColor: Colors.surfaceVariantText
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 190 * root.u
        spacing: 22 * root.u

        Digit { index: 0 }
        Digit { index: 1 }

        LockPart {
            line: tl
            anchors.verticalCenter: parent.verticalCenter
            at: 480
            dur: 300
            fromScale: 0.4
            fade: 2

            Column {
                spacing: 36 * root.u
                leftPadding: 6 * root.u
                rightPadding: 6 * root.u
                Repeater {
                    model: 2
                    Rectangle {
                        Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
                        width: 30 * root.u
                        height: width
                        radius: width / 2
                        color: Colors.surfaceText
                        opacity: 0.9
                    }
                }
            }
        }

        Digit { index: 2 }
        Digit { index: 3 }
    }

    LockPart {
        line: tl
        visible: root.cfg.showDate !== false
        anchors.horizontalCenter: parent.horizontalCenter
        y: 500 * root.u
        at: 520
        dur: 420
        dy: 24 * root.u

        CustomText {
            content: LockSession.weekday + ", " + LockSession.month + " " + LockSession.dayNum
            size: Math.round(40 * root.u)
            renderType: root.preview ? Text.CurveRendering : Text.NativeRendering
            weight: 600
        }
    }

    Row {
        visible: root.cfg.showStatus !== false && !root.greeter
        anchors.horizontalCenter: parent.horizontalCenter
        y: 588 * root.u
        spacing: 40 * root.u

        Repeater {
            model: status.entries

            delegate: LockPart {
                id: chip
                required property var modelData
                required property int index
                line: tl
                fromScale: 0.6
                at: 580 + chip.index * 60
                dur: 420
                curve: tl.spring
                fade: 3

                Column {
                    spacing: 12 * root.u

                    MaterialShapes.ShapeCanvas {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 92 * root.u
                        height: width
                        roundedPolygon: ShapeLibrary.get(root.chipShapes[chip.index % root.chipShapes.length])
                        color: Colors.secondaryContainer

                        MaterialIconSymbol {
                            anchors.centerIn: parent
                            content: chip.modelData.icon
                            iconSize: Math.round(40 * root.u)
                            customColor: Colors.secondaryContainerText
                        }
                    }

                    CustomText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        content: chip.modelData.value
                        size: Math.round(20 * root.u)
                        weight: 500
                        customColor: Colors.surfaceVariantText
                    }
                }
            }
        }
    }

    LockPart {
        line: tl
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height - height - 92 * root.u
        at: 600
        dur: 460
        dy: 30 * root.u

        RowLayout {
            spacing: 18 * root.u

            LockShapeImage {
                Layout.preferredWidth: 92 * root.u
                Layout.preferredHeight: 92 * root.u
                Layout.alignment: Qt.AlignTop
                visible: LockSession.cfg.showAvatar !== false
                source: SettingsConfig.general.profile ?? ""
                shapeName: (root.context?.unlockInProgress ?? false) ? "softBurst"
                         : (root.context?.showFailure ?? false) ? "clover4" : "cookie9"
            }

            LockAuthField {
                id: auth
                context: root.context
                fieldWidth: 460 * root.u
                fieldHeight: 80 * root.u
                fieldColor: Colors.surfaceContainerHigh
                submitRadius: 18 * root.u
                placeholder: "Password"
                placeholderSize: Math.round(24 * root.u)
                showLockIcon: false
                submitAlways: true
            }
        }
    }

    LockPart {
        line: tl
        visible: root._music
        x: 72 * root.u
        y: root.height - height - 100 * root.u
        at: 680
        dur: 460
        dx: -30 * root.u

        Rectangle {
            Behavior on color { enabled: Colors.shifting; ColorAnimation { duration: Colors.shiftMs; easing.type: Easing.OutCubic } }
            width: musicRow.implicitWidth + 34 * root.u
            height: 84 * root.u
            radius: 26 * root.u
            color: Colors.surfaceContainer

            RowLayout {
                id: musicRow
                anchors.left: parent.left
                anchors.leftMargin: 12 * root.u
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16 * root.u

                LockShapeImage {
                    Layout.preferredWidth: 60 * root.u
                    Layout.preferredHeight: 60 * root.u
                    source: ServiceMusic.activeTrack?.artUrl ?? ""
                    trackKey: (ServiceMusic.activeTrack?.title ?? "") + "|" + (ServiceMusic.activeTrack?.artist ?? "")
                    sourceSize: 512
                    shapeName: "cookie12"
                    fallbackIcon: "music_note"
                }

                ColumnLayout {
                    spacing: 0
                    CustomText {
                        Layout.maximumWidth: 300 * root.u
                        content: ServiceMusic.activeTrack?.title ?? ""
                        size: Math.round(21 * root.u)
                        weight: 600
                    }
                    CustomText {
                        Layout.maximumWidth: 300 * root.u
                        content: ServiceMusic.activeTrack?.artist ?? ""
                        size: Math.round(17 * root.u)
                        weight: 400
                        customColor: Colors.surfaceVariantText
                    }
                }

                M3IconButton {
                    implicitWidth: 48 * root.u
                    implicitHeight: 48 * root.u
                    icon: ServiceMusic.isPlaying ? "pause" : "play_arrow"
                    iconSize: Math.round(24 * root.u)
                    onClicked: ServiceMusic.togglePlaying()
                }
            }
        }
    }

    LockPart {
        line: tl
        visible: root.cfg.showPower !== false
        x: root.width - width - 72 * root.u
        y: root.height - height - 104 * root.u
        at: 680
        dur: 460
        dx: 30 * root.u

        LockPowerActions {
            variant: "icons"
            box: 64 * root.u
            iconPx: Math.round(28 * root.u)
            spacing: 14 * root.u
            tone: Colors.surfaceVariantText
            plate: Colors.surfaceContainerHigh
            plateHover: Colors.surfaceContainerHighest
        }
    }
}
